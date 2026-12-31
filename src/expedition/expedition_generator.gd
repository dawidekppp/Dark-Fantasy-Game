class_name ExpeditionGenerator
extends RefCounted
## Builds the land of one expedition from {kind, seed, tier}: a bowl of country about 2 to 3 km wide, closed by high
## ground and open to the water on one side. Shape and contents follow Regions; the seed decides everything else.
## Steps: ground with cliffs, valleys and lake beds, then erosion and rivers, then the camp, places, deposits and trails.

const VERSION := 2
const G := WorldData.GRID
const CELL := WorldData.CELL
const HALF := WorldData.HALF
const BLOCKS := 27
const B := WorldData.Biome

var _w: WorldData
var _def := {}
var _radius := 1100.0
var _sea := Vector2.DOWN
var _shore := 0.0
var _anchors := PackedVector2Array()
var _anchor_biome := PackedInt32Array()
var _lakes: Array[Vector4] = []            ## x, z, radius, level of the bed
var _n: Dictionary[String, FastNoiseLite] = {}
var _blocks: Array[Dictionary] = []
var _mutex := Mutex.new()


func generate(place: Dictionary, report := Callable()) -> WorldData:
	_def = Conditions.shaped(place)
	_radius = Regions.radius(int(place.tier))
	_w = WorldData.new()
	_w.world_seed = int(place.seed)
	_w.settlement = Vector3(1e7, 0, 1e7)   # No camp yet, so nothing is levelled.
	_w.settlement_flat = 11.0
	_w.settlement_blend = 24.0
	_w.setup_noise()
	_setup()
	_say(report, 0.03, "Leaving the road behind")
	_blocks.resize(BLOCKS)
	var group := WorkerThreadPool.add_group_task(_layout_block, BLOCKS, -1, true, "expedition layout")
	WorkerThreadPool.wait_for_group_task_completion(group)
	for b in _blocks:
		_w.height.append_array(b.h)
		_w.rough.append_array(b.r)
		_w.rim.append_array(b.m)
		_w.biome.append_array(b.b)
	_blocks.clear()
	_say(report, 0.2, "Following the water")
	var hydro := Hydrology.new(_w)
	hydro.river_cells = 700
	hydro.lake_spacing = 300.0
	hydro.lake_target = int(_def.lakes[1]) + 1
	hydro.erode()
	_say(report, 0.55, "Finding the fords")
	hydro.build_water()
	_w.build_river_index()
	_say(report, 0.75, "Reading the old maps")
	var placer := ExpeditionPlacer.new(_w, place, _radius, _sea)
	placer.place()
	_w.build_pads(PoiPlacer.PADS.merged(ExpeditionPlacer.EXTRA_PADS))
	_say(report, 0.92, "Looking for a trail")
	Trails.new(_w).build()
	_w.raise_banks()
	_say(report, 1.0, "Making camp")
	return _w


func _say(report: Callable, f: float, msg: String) -> void:
	if report.is_valid():
		report.call(f, msg)


func _setup() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([_w.world_seed, "expedition"])
	_sea = Vector2.from_angle(rng.randf() * TAU)
	_shore = _radius * float(_def.sea)
	var defs := {   # wavelength in metres, octaves, ridged
		warp_x = [700.0, 3, false], warp_z = [700.0, 3, false], coast = [620.0, 4, false], cliff = [520.0, 2, false], island = [330.0, 3, false], hill = [430.0, 4, false], roll = [170.0, 3, false],
		ridge = [900.0, 5, true], mesa = [380.0, 3, false], bog = [130.0, 3, false], rim = [620.0, 5, true], edge = [900.0, 3, false], spur = [420.0, 4, true], tor = [280.0, 2, false], scarp = [760.0, 3, false], vale = [980.0, 2, false],
	}
	var i := 0
	for k: String in defs:
		var n := FastNoiseLite.new()
		n.seed = _w.world_seed % 1000003 + 1000 * (i + 1)
		n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		n.frequency = 1.0 / defs[k][0]
		n.fractal_octaves = defs[k][1]
		n.fractal_type = FastNoiseLite.FRACTAL_RIDGED if defs[k][2] else FastNoiseLite.FRACTAL_FBM
		_n[k] = n
		i += 1
	# Patches of different growth: anchors on a loose grid, each with a biome of the region.
	var bag: Array[int] = []
	for k: String in _def.biomes:
		for q in int(_def.biomes[k]):
			bag.append(int(k))
	var main := bag[0]
	for z in range(-2, 3):
		for x in range(-2, 3):
			_anchors.append(Vector2(x + rng.randf_range(-0.4, 0.4), z + rng.randf_range(-0.4, 0.4)) * _radius * 0.55)
			_anchor_biome.append(bag[rng.randi() % bag.size()] if x != 0 or z != 0 else main)
	var want := rng.randi_range(int(_def.lakes[0]), int(_def.lakes[1]))
	for attempt in 200:
		if _lakes.size() >= want:
			break
		var p := Vector2.from_angle(rng.randf() * TAU) * _radius * 0.72 * sqrt(rng.randf())
		var r := rng.randf_range(75.0, 170.0)
		if _shore - p.dot(_sea) < r + 230.0 or _lakes.any(func(l: Vector4) -> bool: return Vector2(l.x, l.y).distance_to(p) < l.z + r + 160.0):
			continue
		var w := PackedFloat32Array()
		w.resize(WorldData.LAND_BIOMES)
		var lowest := INF
		for a in 8:
			var q := p + Vector2.from_angle(a * TAU / 8.0) * r * 1.1
			lowest = minf(lowest, _ground(q.x, q.y, w).x)
		_lakes.append(Vector4(p.x, p.y, r, lowest - rng.randf_range(6.0, 13.0)))


## (height, roughness, metres past the foot of the boundary) at a point. Fills `w` with the biome weights.
func _ground(x: float, z: float, w: PackedFloat32Array) -> Vector3:
	# --- growth
	var px := x + _n.warp_x.get_noise_2d(x, z) * 260.0
	var pz := z + _n.warp_z.get_noise_2d(x, z) * 260.0
	w.fill(0.0)
	var total := 0.0
	for a in _anchors.size():
		var p := _anchors[a]
		var e := exp(-sqrt((px - p.x) * (px - p.x) + (pz - p.y) * (pz - p.y)) / 48.0)
		w[_anchor_biome[a]] += e
		total += e
	if total < 1e-25:   # Far outside, where nobody goes.
		w.fill(0.0)
		w[int(_def.wall_biome)] = 1.0
	else:
		for b in WorldData.LAND_BIOMES:
			w[b] /= total
	# --- shore and boundary, both in metres
	var c := _shore - (x * _sea.x + z * _sea.y) + _n.coast.get_noise_2d(x, z) * _radius * 0.24
	var land := smoothstep(-45.0, 5.0, c)
	var rm := sqrt(x * x + z * z) - _radius * (1.0 + 0.30 * _n.edge.get_noise_2d(x, z)) + (_n.rim.get_noise_2d(x * 3.0, z * 3.0) + 0.1) * 20.0
	var hn := _n.hill.get_noise_2d(x, z)
	var rn := _n.roll.get_noise_2d(x, z)
	var y: float
	var rg: float
	if c < 0.0:
		y = -minf(-c * 0.05, 30.0) - clampf((-c - 500.0) * 0.05, 0.0, 34.0) + minf(-c * 0.02, 3.0) * hn
		y += smoothstep(0.12, 0.5, _n.island.get_noise_2d(x, z)) * 46.0 * smoothstep(-90.0, -260.0, c)
		rg = 1.6 if y > 0.0 else 1.0
	else:
		var inland := clampf(c / (_radius * 1.5), 0.0, 1.0)
		var bog: float = w[B.SWAMP]
		var firm := 1.0 - smoothstep(0.1, 0.6, bog)
		var bluff := smoothstep(0.02, 0.24, _n.cliff.get_noise_2d(x, z)) * firm
		y = minf(c * 0.035, 4.5) + float(_def.lift) * (1.0 - pow(1.0 - inland, 1.6)) + bluff * 17.0 * smoothstep(6.0, 40.0, c)
		var ramp := smoothstep(20.0, 300.0, c)
		var knoll := smoothstep(0.24, 0.56, _n.tor.get_noise_2d(x, z))
		var add := w[B.GRASSLAND] * (19.0 * hn + 6.0 * rn + 7.0 + 14.0 * knoll)
		add += w[B.TEMPERATE] * (34.0 * hn + 9.0 * rn + 12.0 + 22.0 * knoll)
		add += w[B.ANCIENT] * (42.0 * hn + 10.0 * rn + 18.0 + 26.0 * knoll)
		add += w[B.DARK] * (32.0 * hn + 14.0 * rn + 18.0 + 20.0 * knoll)
		add += w[B.FROZEN] * (40.0 * hn + 10.0 * rn + 22.0 + 20.0 * knoll)
		if w[B.WASTELAND] > 0.01:
			var ms := _n.mesa.get_noise_2d(x, z)
			add += w[B.WASTELAND] * (18.0 + 10.0 * hn + 30.0 * smoothstep(0.06, 0.13, ms) + 28.0 * smoothstep(0.26, 0.32, ms))
		add *= float(_def.relief)
		# Long steps in the land: gentle above and below, a cliff between.
		var st := _n.scarp.get_noise_2d(x, z)
		var step := smoothstep(0.0, 0.035, st) + smoothstep(0.27, 0.3, st)
		add += float(_def.scarp) * step * firm * lerpf(0.35, 1.0, smoothstep(-0.25, 0.2, _n.cliff.get_noise_2d(z, x)))   # Runs out in places, so there is a way up.
		# Winding valleys that join up across the map.
		var va := absf(_n.vale.get_noise_2d(x, z))
		var vale := smoothstep(0.02, 0.2, va)
		if w[B.MOUNTAIN] > 0.01:
			var rd := clampf(_n.ridge.get_noise_2d(x, z) * 0.5 + 0.5, 0.0, 1.0)
			var sp := clampf(_n.spur.get_noise_2d(x, z) * 0.5 + 0.5, 0.0, 1.0)
			add += w[B.MOUNTAIN] * (24.0 + 16.0 * hn + (60.0 + 380.0 * pow(rd, 1.5) + 120.0 * sp * rd) * maxf(float(_def.peaks), 0.3) * lerpf(0.04, 1.0, vale))
		add *= lerpf(1.0, lerpf(0.3, 1.0, vale), float(_def.vale))
		y += add * ramp
		y = lerpf(y, 0.55 + 2.3 * _n.bog.get_noise_2d(x, z) + 1.2 * hn + 5.0 * knoll * smoothstep(0.4, 0.9, knoll), smoothstep(0.15, 0.7, bog))
		rg = 0.9 * w[0] + 1.4 * w[1] + 1.9 * w[2] + 2.2 * w[3] + 0.7 * w[4] + 9.0 * w[5] + 2.2 * w[6] + 5.5 * w[7]
		rg += 2.6 * smoothstep(0.05, 0.0, absf(st - 0.017)) * float(_def.scarp) / 20.0 * firm   # Rock shows where the land breaks.
		rg = lerpf(0.5, rg, ramp)
	if rm > -40.0:
		var wall: float = _def.wall
		var climb := clampf(rm / 460.0, 0.0, 1.0)
		var rr := clampf(_n.rim.get_noise_2d(x, z) * 0.5 + 0.5, 0.0, 1.0)
		y += land * (wall * smoothstep(0.0, lerpf(34.0, 78.0, clampf((wall - 80.0) / 150.0, 0.0, 1.0)), rm) + climb * wall * (0.5 + 1.6 * rr))
		rg += land * 7.0 * smoothstep(10.0, 90.0, rm)
		var mt := smoothstep(20.0, 120.0, rm) * land
		for b in WorldData.LAND_BIOMES:
			w[b] = lerpf(w[b], 1.0 if b == int(_def.wall_biome) else 0.0, mt)
	return Vector3(y, rg, rm if land > 0.02 else -1000.0)


func _layout_block(block: int) -> void:
	var rows := G / BLOCKS
	var h := PackedFloat32Array()
	var r := PackedFloat32Array()
	var m := PackedFloat32Array()
	var bio := PackedByteArray()
	h.resize(rows * G)
	r.resize(rows * G)
	m.resize(rows * G)
	bio.resize(rows * G * WorldData.LAND_BIOMES)
	var w := PackedFloat32Array()
	w.resize(WorldData.LAND_BIOMES)
	var k := 0
	for j in rows:
		var z := (block * rows + j) * CELL - HALF
		for i in G:
			var x := i * CELL - HALF
			var g := _ground(x, z, w)
			for l in _lakes:
				var d := Vector2(l.x - x, l.y - z).length() / (l.z * (1.0 + 0.55 * _n.roll.get_noise_2d(x * 0.8, z * 0.8)))
				if d < 1.5:
					g.x = lerpf(g.x, l.w, 1.0 - smoothstep(0.45, 1.5, d))
					g.y *= smoothstep(0.7, 1.5, d)
			h[k] = g.x
			r[k] = g.y
			m[k] = g.z
			for b in WorldData.LAND_BIOMES:
				bio[k * WorldData.LAND_BIOMES + b] = int(w[b] * 255.0 + 0.5)
			k += 1
	_mutex.lock()
	_blocks[block] = {h = h, r = r, m = m, b = bio}
	_mutex.unlock()
