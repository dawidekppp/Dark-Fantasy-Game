class_name WorldData
extends RefCounted
## Immutable result of world generation plus the deterministic height function.
## Every query is thread-safe: nothing here is written after WorldGenerator finishes.

const SIZE := 8192.0          ## World edge length in metres.
const HALF := 4096.0
const CELL := 16.0            ## Macro grid spacing.
const GRID := 513             ## Macro grid samples per side.
const SEA_LEVEL := 0.0
const HASH_CELL := 64.0       ## Spatial hash used for river segments.
const HASH_N := 128
const STRATA := 19.0               ## Thickness of the rock layers that form cliff bands.
const RIVER_BANK := 26.0      ## Distance over which river banks blend into the terrain.
const CAVES: Array[String] = ["cave_rock", "cave_ice", "cave_sea"]   ## Dug into a hill of their own.
const CAVE_HILL := 46.0            ## Reach of the hill around a cave.
const ROAD_N := 2048               ## Road distance field, 4 m per texel.
const ROAD_REACH := 24.0           ## Metres covered by the field on both sides of a road.
const SEG := 8                ## Floats per river segment: ax az bx bz level_a level_b half_a half_b

enum Biome { GRASSLAND, TEMPERATE, ANCIENT, DARK, SWAMP, MOUNTAIN, FROZEN, WASTELAND, COAST, OCEAN }
const LAND_BIOMES := 8

var world_seed := 0
var height := PackedFloat32Array()
var rough := PackedFloat32Array()        ## Amplitude of the fine detail noise.
var rim := PackedFloat32Array()          ## Metres past the foot of the boundary wall (negative = inside).
var biome := PackedByteArray()           ## LAND_BIOMES weights per macro cell, 0..255.
var lake_id := PackedInt32Array()        ## -1 or index into lakes (grown by one cell so shores are covered).
var lakes: Array[Dictionary] = []        ## {level, cells, frozen, cx, cz}
var rivers: Array[PackedFloat32Array] = []  ## Smoothed polylines: x z level half_width per point.
var river_prox := PackedByteArray()      ## 0..255 closeness to running water, for ground textures.
var pois: Array[Dictionary] = []         ## {id, type, name, x, z, rot, scale}
var roads: Array[PackedVector2Array] = []   ## Smoothed centre lines.
var bridges: Array[Dictionary] = []      ## {x, z, rot, length, level}
var scenery: Array[Dictionary] = []      ## Solid things that are not places: {x, z}. Filled by PoiStreamer; giants walk round them.
var road_field := PackedByteArray()      ## RG8: distance to the nearest road (0..255 = 0..ROAD_REACH), signed distance (128 = centre).
var settlement := Vector3.ZERO
var settlement_rot := 0.0
var settlement_flat := 74.0       ## Levelled ground around the settlement or camp, then the width over which it blends into the land.
var settlement_blend := 80.0
## Only on expeditions: where the sea lies, metres from the middle to the shoreline that way, and the radius of the land.
var sea_dir := Vector2.ZERO
var shore_line := 0.0
var land_radius := 0.0
var glades: Array[Vector3] = []   ## x, z, radius of open ground in the woods. Grass and flowers grow there, trees do not.

var _segs := PackedFloat32Array()
var _pads := PackedFloat32Array()       ## x, z, level, flat radius, blend width, rotation, hill height per levelled building site.
var _pad_hash: Array[PackedInt32Array] = []
var _hash: Array[PackedInt32Array] = []
var _detail := FastNoiseLite.new()
var _crag := FastNoiseLite.new()


func setup_noise() -> void:
	_detail.seed = world_seed * 7 + 101
	_detail.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_detail.frequency = 1.0 / 62.0
	_detail.fractal_octaves = 4
	_detail.fractal_gain = 0.42
	_crag.seed = world_seed * 7 + 202
	_crag.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_crag.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	_crag.frequency = 1.0 / 120.0
	_crag.fractal_octaves = 4


## Builds the river segment list and its spatial hash from `rivers`.
func build_river_index() -> void:
	_segs = PackedFloat32Array()
	_hash.clear()
	_hash.resize(HASH_N * HASH_N)
	for i in _hash.size():
		_hash[i] = PackedInt32Array()
	for line in rivers:
		for i in range(0, line.size() - 4, 4):
			var id := _segs.size() / SEG
			_segs.append_array([line[i], line[i + 1], line[i + 4], line[i + 5], line[i + 2], line[i + 6], line[i + 3], line[i + 7]])
			var pad := maxf(line[i + 3], line[i + 7]) + RIVER_BANK + 1.0
			var x0 := clampi(int((minf(line[i], line[i + 4]) - pad + HALF) / HASH_CELL), 0, HASH_N - 1)
			var x1 := clampi(int((maxf(line[i], line[i + 4]) + pad + HALF) / HASH_CELL), 0, HASH_N - 1)
			var z0 := clampi(int((minf(line[i + 1], line[i + 5]) - pad + HALF) / HASH_CELL), 0, HASH_N - 1)
			var z1 := clampi(int((maxf(line[i + 1], line[i + 5]) + pad + HALF) / HASH_CELL), 0, HASH_N - 1)
			for z in range(z0, z1 + 1):
				for x in range(x0, x1 + 1):
					_hash[z * HASH_N + x].append(id)


## Levels the ground under points of interest. `sizes` maps place types to Vector2(flat radius, blend width).
func build_pads(sizes: Dictionary) -> void:
	var list := PackedFloat32Array()
	for p in pois:
		if not sizes.has(p.type):
			continue
		var s: Vector2 = sizes[p.type]
		var level := height_at(p.x, p.z) * 2.0
		var lowest := INF
		for i in 8:
			var h := height_at(p.x + cos(i * TAU / 8.0) * s.x * 0.8, p.z + sin(i * TAU / 8.0) * s.x * 0.8)
			level += h
			lowest = minf(lowest, h)
		level = lerpf(level / 10.0, lowest, 0.45)   # Sites are cut into a slope more than they are heaped up.
		if p.type in CAVES:   # Dug into the slope: level with the ground in front of the mouth.
			level = height_at(p.x + sin(p.rot) * s.x, p.z + cos(p.rot) * s.x)
		list.append_array([p.x, p.z, level, s.x, s.y, p.rot, 7.0 if p.type in CAVES else 0.0])
	_set_pads(list)


## Firm ground above the water at both ends of every bridge, so it can be stepped on wherever the banks are low.
func raise_banks() -> void:
	var list := _pads.duplicate()
	for b in bridges:
		for s: float in [-1.0, 1.0]:
			var x: float = b.x + sin(b.rot) * s * (b.length * 0.5 + 4.0)
			var z: float = b.z + cos(b.rot) * s * (b.length * 0.5 + 4.0)
			var h := height_at(x, z)
			if h < b.level + 1.25:
				list.append_array([x, z, b.level + 1.5, 4.5, 6.0, 0.0, 0.0])
	_set_pads(list)


func _set_pads(list: PackedFloat32Array) -> void:
	var cells: Array[PackedInt32Array] = []
	cells.resize(HASH_N * HASH_N)
	for i in cells.size():
		cells[i] = PackedInt32Array()
	for i in range(0, list.size(), 7):
		var r := maxf(list[i + 3] + list[i + 4], CAVE_HILL if list[i + 6] > 0.0 else 0.0)
		for z in range(clampi(int((list[i + 1] - r + HALF) / HASH_CELL), 0, HASH_N - 1), clampi(int((list[i + 1] + r + HALF) / HASH_CELL), 0, HASH_N - 1) + 1):
			for x in range(clampi(int((list[i] - r + HALF) / HASH_CELL), 0, HASH_N - 1), clampi(int((list[i] + r + HALF) / HASH_CELL), 0, HASH_N - 1) + 1):
				cells[z * HASH_N + x].append(i)
	_pads = list
	_pad_hash = cells


# ---------------------------------------------------------------- height

## Terrain height at a point. Must stay identical to fill_heights().
func height_at(x: float, z: float) -> float:
	var gx := clampf((x + HALF) / CELL, 1.0, GRID - 3.001)
	var gz := clampf((z + HALF) / CELL, 1.0, GRID - 3.001)
	var ix := int(gx)
	var iz := int(gz)
	var tx := gx - ix
	var tz := gz - iz
	var wx := _bspline(tx)
	var wz := _bspline(tz)
	var h := 0.0
	for j in 4:
		var o := (iz - 1 + j) * GRID + ix - 1
		h += wz[j] * (height[o] * wx.x + height[o + 1] * wx.y + height[o + 2] * wx.z + height[o + 3] * wx.w)
	var o2 := iz * GRID + ix
	var r := lerpf(lerpf(rough[o2], rough[o2 + 1], tx), lerpf(rough[o2 + GRID], rough[o2 + GRID + 1], tx), tz)
	return _finish(x, z, h, r)


## Fills an n*n grid of heights starting at (x0, z0) with the given spacing.
func fill_heights(x0: float, z0: float, step: float, n: int) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(n * n)
	var hgt := height
	var rgh := rough
	var c0 := clampi(int(clampf((x0 + HALF) / CELL, 1.0, GRID - 3.001)) - 1, 0, GRID - 1)
	var c1 := clampi(int(clampf((x0 + step * (n - 1) + HALF) / CELL, 1.0, GRID - 3.001)) + 2, 0, GRID - 1)
	var col := PackedFloat32Array()
	var colr := PackedFloat32Array()
	col.resize(c1 - c0 + 1)
	colr.resize(c1 - c0 + 1)
	var k := 0
	for j in n:
		var z := z0 + j * step
		var gz := clampf((z + HALF) / CELL, 1.0, GRID - 3.001)
		var iz := int(gz)
		var tz := gz - iz
		var wz := _bspline(tz)
		var base := (iz - 1) * GRID
		for c in range(c0, c1 + 1):
			var o := base + c
			col[c - c0] = hgt[o] * wz.x + hgt[o + GRID] * wz.y + hgt[o + GRID * 2] * wz.z + hgt[o + GRID * 3] * wz.w
			colr[c - c0] = lerpf(rgh[o + GRID], rgh[o + GRID * 2], tz)
		for i in n:
			var x := x0 + i * step
			var gx := clampf((x + HALF) / CELL, 1.0, GRID - 3.001)
			var ix := int(gx)
			var t := gx - ix
			var q := ix - 1 - c0
			var t2 := t * t
			var t3 := t2 * t
			var h := (col[q] * (1.0 - 3.0 * t + 3.0 * t2 - t3) + col[q + 1] * (4.0 - 6.0 * t2 + 3.0 * t3) + col[q + 2] * (1.0 + 3.0 * t + 3.0 * t2 - 3.0 * t3) + col[q + 3] * t3) / 6.0
			out[k] = _finish(x, z, h, lerpf(colr[q + 1], colr[q + 2], t))
			k += 1
	return out


func _bspline(t: float) -> Vector4:
	var t2 := t * t
	var t3 := t2 * t
	return Vector4(1.0 - 3.0 * t + 3.0 * t2 - t3, 4.0 - 6.0 * t2 + 3.0 * t3, 1.0 + 3.0 * t + 3.0 * t2 - 3.0 * t3, t3) / 6.0


## Adds detail noise, the settlement plateau and river channels to the macro height.
func _finish(x: float, z: float, h: float, r: float) -> float:
	h += _detail.get_noise_2d(x, z) * r
	if r > 2.0:
		var c := _crag.get_noise_2d(x, z)
		h += (c - 0.2) * (r - 2.0) * 1.3
		# Hard and soft rock layers: cliffs and ledges that follow the contour lines.
		var bed := _detail.get_noise_2d(z * 0.13 + 700.0, x * 0.13)
		var k := clampf((r - 2.4) / 5.0, 0.0, 1.0) * smoothstep(-0.38, 0.4, bed) * 0.62 * (1.0 - smoothstep(13.0, 16.0, r))
		if k > 0.0:
			var q := h / (STRATA * (1.0 + 0.45 * sin(h * 0.021))) + c * 0.8 + bed * 2.2
			var f := q - floorf(q)
			h += (smoothstep(0.05, 0.5, f) - f) * STRATA * k
	var dx := x - settlement.x
	var dz := z - settlement.z
	var d2 := dx * dx + dz * dz
	if d2 < (settlement_flat + settlement_blend) * (settlement_flat + settlement_blend):
		h = lerpf(settlement.y, h, smoothstep(settlement_flat, settlement_flat + settlement_blend, sqrt(d2)))
	var hx := int((x + HALF) / HASH_CELL)
	var hz := int((z + HALF) / HASH_CELL)
	if hx < 0 or hz < 0 or hx >= HASH_N or hz >= HASH_N:
		return h
	if not _pad_hash.is_empty():
		for i in _pad_hash[hz * HASH_N + hx]:
			var px := x - _pads[i]
			var pz := z - _pads[i + 1]
			var pd := sqrt(px * px + pz * pz)
			if pd < _pads[i + 3] + _pads[i + 4]:
				h = lerpf(_pads[i + 2], h, smoothstep(_pads[i + 3], _pads[i + 3] + _pads[i + 4], pd))
			if _pads[i + 6] > 0.0 and pd < CAVE_HILL:
				h += _pads[i + 6] * _cave_hill(px, pz, _pads[i + 5])
	var ids := _hash[hz * HASH_N + hx]
	if ids.is_empty():
		return h
	var near := _nearest_segment(ids, x, z)
	var d := near.x
	var level := near.y
	var w := near.z
	if d < w:
		var q := d / w
		return level + 0.25 - (0.9 + w * 0.24) * (1.0 - q * q * q)
	if d < w + RIVER_BANK:
		var e := d - w
		return lerpf(level + 0.25 + e * 0.32, h, smoothstep(0.0, RIVER_BANK, e))
	return h


## Shape (0..1) of the hill that a cave lies in: a horseshoe around the rock shell, open in front of the mouth.
func _cave_hill(px: float, pz: float, rot: float) -> float:
	var v := px * sin(rot) + pz * cos(rot)     # Towards the mouth.
	var u := px * cos(rot) - pz * sin(rot)
	var out := Vector2(u, v - clampf(v, -7.0, 9.0)).length() - lerpf(6.7, 4.4, smoothstep(-5.0, 5.0, v))
	if out <= 0.0:
		return 0.0
	var lumps := 0.82 + 0.36 * _crag.get_noise_2d(px * 2.2 + 300.0, pz * 2.2)
	return smoothstep(0.0, 2.4, out) * (1.0 - smoothstep(2.0, 27.0, out)) * smoothstep(15.0, 6.0, v) * lumps


## Returns (distance, water level, half width, 0) for the closest river segment.
func _nearest_segment(ids: PackedInt32Array, x: float, z: float) -> Vector4:
	var best := 1e9
	var res := Vector4(1e9, 0.0, 1.0, 0.0)
	var s := _segs
	for id in ids:
		var o := id * SEG
		var ax := s[o]
		var az := s[o + 1]
		var bx := s[o + 2] - ax
		var bz := s[o + 3] - az
		var t := clampf(((x - ax) * bx + (z - az) * bz) / maxf(bx * bx + bz * bz, 0.001), 0.0, 1.0)
		var ex := x - ax - bx * t
		var ez := z - az - bz * t
		var w := lerpf(s[o + 6], s[o + 7], t)
		var d := sqrt(ex * ex + ez * ez)
		if d - w < best:
			best = d - w
			res = Vector4(d, lerpf(s[o + 4], s[o + 5], t), w, 0.0)
	return res


func ground(p: Vector3) -> Vector3:
	return Vector3(p.x, height_at(p.x, p.z), p.z)


func normal_at(x: float, z: float, e := 1.0) -> Vector3:
	return Vector3(height_at(x - e, z) - height_at(x + e, z), 2.0 * e, height_at(x, z - e) - height_at(x, z + e)).normalized()


# ---------------------------------------------------------------- water

## Water surface height at a point, or -INF when the point is dry land. `frozen` lakes are reported as dry.
func water_level_at(x: float, z: float, ground: float) -> float:
	var level := -INF
	if ground < SEA_LEVEL:
		level = SEA_LEVEL
	var lake := lake_at(x, z)
	if lake >= 0 and not lakes[lake].frozen and lakes[lake].level > ground:
		level = maxf(level, lakes[lake].level)
	var r := river_at(x, z)
	if r.x < r.z and r.y > ground and not is_frozen(x, z):
		level = maxf(level, r.y)
	return level


func lake_at(x: float, z: float) -> int:
	var ix := clampi(roundi((x + HALF) / CELL), 0, GRID - 1)
	var iz := clampi(roundi((z + HALF) / CELL), 0, GRID - 1)
	return lake_id[iz * GRID + ix]


## (distance to centre line, level, half width, 0); distance is 1e9 when no river is near.
func river_at(x: float, z: float) -> Vector4:
	var hx := int((x + HALF) / HASH_CELL)
	var hz := int((z + HALF) / HASH_CELL)
	if hx < 0 or hz < 0 or hx >= HASH_N or hz >= HASH_N:
		return Vector4(1e9, 0, 1, 0)
	return _nearest_segment(_hash[hz * HASH_N + hx], x, z)


## Metres to the centre line of the nearest road, at most ROAD_REACH.
func road_distance_at(x: float, z: float) -> float:
	if road_field.is_empty():
		return ROAD_REACH
	var gx := clampf((x + HALF) / SIZE * ROAD_N - 0.5, 0.0, ROAD_N - 1.001)
	var gz := clampf((z + HALF) / SIZE * ROAD_N - 0.5, 0.0, ROAD_N - 1.001)
	var ix := int(gx)
	var iz := int(gz)
	var o := (iz * ROAD_N + ix) * 2
	var row := ROAD_N * 2
	return lerpf(lerpf(road_field[o], road_field[o + 2], gx - ix), lerpf(road_field[o + row], road_field[o + row + 2], gx - ix), gz - iz) / 255.0 * ROAD_REACH


func is_frozen(x: float, z: float) -> bool:
	return biome_weight(x, z, Biome.FROZEN) > 0.6


# ---------------------------------------------------------------- biomes

func _cell(x: float, z: float) -> int:
	var ix := clampi(roundi((x + HALF) / CELL), 0, GRID - 1)
	var iz := clampi(roundi((z + HALF) / CELL), 0, GRID - 1)
	return iz * GRID + ix


## Bilinear weight of one land biome (0..1).
func biome_weight(x: float, z: float, b: int) -> float:
	var gx := clampf((x + HALF) / CELL, 0.0, GRID - 1.001)
	var gz := clampf((z + HALF) / CELL, 0.0, GRID - 1.001)
	var ix := int(gx)
	var iz := int(gz)
	var o := (iz * GRID + ix) * LAND_BIOMES + b
	var row := GRID * LAND_BIOMES
	return lerpf(lerpf(biome[o], biome[o + LAND_BIOMES], gx - ix), lerpf(biome[o + row], biome[o + row + LAND_BIOMES], gx - ix), gz - iz) / 255.0


func rim_at(x: float, z: float) -> float:
	return rim[_cell(x, z)]


## Dominant biome including the height-derived coast and ocean.
func biome_at(x: float, z: float, ground := INF) -> int:
	if ground == INF:
		ground = height_at(x, z)
	var o := _cell(x, z) * LAND_BIOMES
	if ground < -0.6 and biome[o + Biome.SWAMP] < 110:
		return Biome.OCEAN
	var best := 0
	for b in range(1, LAND_BIOMES):
		if biome[o + b] > biome[o + best]:
			best = b
	if ground < 3.2 and best != Biome.SWAMP:
		return Biome.COAST
	return best


# ---------------------------------------------------------------- textures

## Two RGBA8 weight maps, an auxiliary map (R river proximity, G rim, B swamp and lake dampness) and the road field for the terrain shader.
func build_textures() -> Array[ImageTexture]:
	var a := PackedByteArray()
	var b := PackedByteArray()
	var c := PackedByteArray()
	a.resize(GRID * GRID * 4)
	b.resize(GRID * GRID * 4)
	c.resize(GRID * GRID * 4)
	for i in GRID * GRID:
		var s := i * LAND_BIOMES
		var d := i * 4
		a[d] = biome[s]; a[d + 1] = biome[s + 1]; a[d + 2] = biome[s + 2]; a[d + 3] = biome[s + 3]
		b[d] = biome[s + 4]; b[d + 1] = biome[s + 5]; b[d + 2] = biome[s + 6]; b[d + 3] = biome[s + 7]
		c[d] = river_prox[i]
		c[d + 1] = int(clampf(rim[i] / 200.0, 0.0, 1.0) * 255.0)
		c[d + 2] = 255 if lake_id[i] >= 0 else 0
		c[d + 3] = 255
	var res: Array[ImageTexture] = []
	for bytes: PackedByteArray in [a, b, c]:
		res.append(ImageTexture.create_from_image(Image.create_from_data(GRID, GRID, false, Image.FORMAT_RGBA8, bytes)))
	res.append(ImageTexture.create_from_image(Image.create_from_data(ROAD_N, ROAD_N, false, Image.FORMAT_RG8, road_field)))
	return res

