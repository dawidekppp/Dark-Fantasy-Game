class_name WorldGenerator
extends RefCounted
## Turns a seed into a WorldData. Pipeline:
##   1. layout: warped biome regions, coast, boundary wall, macro height (threaded)
##   2. hydrology: drain, erode along flow lines, drain again, pick lakes, trace rivers
##   3. settlement and points of interest
##   4. roads and bridges between them
## The structure (sea south, wall on the other sides, snow behind an inner range) is fixed; the seed moves everything within it.

const VERSION := 3            ## Bump when output changes. Saves store it, so old positions can be moved to safe ground.
const G := WorldData.GRID
const CELL := WorldData.CELL
const HALF := WorldData.HALF
const BLOCKS := 27            ## 513 rows / 19
const B := WorldData.Biome

## [biome, u, v] anchor points in -1..1 space (v = +1 is south).
const ANCHORS := [
	[B.GRASSLAND, 0.02, 0.44], [B.GRASSLAND, 0.36, 0.52], [B.GRASSLAND, -0.18, 0.60],
	[B.TEMPERATE, -0.20, 0.20], [B.TEMPERATE, 0.27, 0.17], [B.TEMPERATE, 0.62, 0.52],
	[B.ANCIENT, -0.60, 0.02], [B.ANCIENT, -0.42, -0.18],
	[B.DARK, 0.02, -0.12], [B.DARK, -0.72, -0.36],
	[B.SWAMP, -0.58, 0.46], [B.SWAMP, -0.70, 0.60],
	[B.WASTELAND, 0.64, 0.12], [B.WASTELAND, 0.60, -0.20],
	[B.MOUNTAIN, -0.38, -0.46], [B.MOUNTAIN, 0.02, -0.42], [B.MOUNTAIN, 0.40, -0.47], [B.MOUNTAIN, 0.78, -0.42],
	[B.FROZEN, -0.55, -0.74], [B.FROZEN, -0.10, -0.72], [B.FROZEN, 0.35, -0.75], [B.FROZEN, 0.70, -0.70],
]

var _w: WorldData
var _anchors := PackedVector2Array()
var _anchor_biome := PackedInt32Array()
var _mirror := 1.0
var _n := {}
var _passes := PackedFloat32Array()
var _mutex := Mutex.new()
var _blocks: Array[Dictionary] = []


static func seed_from_text(text: String) -> int:
	text = text.strip_edges()
	if text.is_empty():
		return randi() & 0x7fffffff
	return (text.to_int() if text.is_valid_int() else hash(text)) & 0x7fffffff


## `report` is called as report.call(fraction, message) and may be invoked from a worker thread.
func generate(world_seed: int, report := Callable()) -> WorldData:
	_w = WorldData.new()
	_w.world_seed = world_seed
	_w.setup_noise()
	_setup(world_seed)
	_say(report, 0.02, "Raising the land")
	_blocks.resize(BLOCKS)
	var group := WorkerThreadPool.add_group_task(_layout_block, BLOCKS, -1, true, "world layout")
	WorkerThreadPool.wait_for_group_task_completion(group)
	for b in _blocks:
		_w.height.append_array(b.h)
		_w.rough.append_array(b.r)
		_w.rim.append_array(b.m)
		_w.biome.append_array(b.b)
	_blocks.clear()
	_say(report, 0.35, "Letting the rain fall")
	var hydro := Hydrology.new(_w)
	hydro.erode()
	_say(report, 0.6, "Carving rivers and lakes")
	hydro.build_water()
	_say(report, 0.85, "Settling the frontier")
	_w.build_river_index()
	var placer := PoiPlacer.new(_w)
	placer.place_settlement(Vector2(_anchors[0].x, _anchors[0].y) * HALF)
	placer.place_points_of_interest()
	_w.build_pads(PoiPlacer.PADS)
	_say(report, 0.93, "Wearing down the roads")
	RoadNetwork.new(_w).build()
	_say(report, 1.0, "The world is ready")
	return _w


func _say(report: Callable, f: float, msg: String) -> void:
	if report.is_valid():
		report.call(f, msg)


func _setup(s: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([s, "layout"])
	_mirror = -1.0 if rng.randf() < 0.5 else 1.0
	for a: Array in ANCHORS:
		_anchor_biome.append(a[0])
		_anchors.append(Vector2(a[1] * _mirror + rng.randf_range(-0.07, 0.07), a[2] + rng.randf_range(-0.06, 0.06)))
	for i in 3:
		_passes.append(-0.55 + 0.55 * i + rng.randf_range(-0.14, 0.14))
	var defs := {  # name: [wavelength m, octaves, ridged]
		warp_x = [2300.0, 4, false], warp_z = [2300.0, 4, false], coast = [1500.0, 4, false], cliff = [1100.0, 2, false], island = [620.0, 3, false],
		hill = [640.0, 4, false], roll = [230.0, 3, false], ridge = [1500.0, 5, true], mesa = [430.0, 3, false], bog = [130.0, 3, false], rim = [900.0, 5, true], edge = [1300.0, 3, false],
		range = [2100.0, 2, true], spur = [560.0, 4, true], bend = [900.0, 3, false], tor = [340.0, 2, false],
	}
	var i := 0
	for k: String in defs:
		var n := FastNoiseLite.new()
		n.seed = s + 1000 * (i + 1)
		n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		n.frequency = 1.0 / defs[k][0]
		n.fractal_octaves = defs[k][1]
		n.fractal_type = FastNoiseLite.FRACTAL_RIDGED if defs[k][2] else FastNoiseLite.FRACTAL_FBM
		_n[k] = n
		i += 1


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
	var warp_x: FastNoiseLite = _n.warp_x
	var warp_z: FastNoiseLite = _n.warp_z
	var coast: FastNoiseLite = _n.coast
	var cliff: FastNoiseLite = _n.cliff
	var island: FastNoiseLite = _n.island
	var hill: FastNoiseLite = _n.hill
	var roll: FastNoiseLite = _n.roll
	var ridge: FastNoiseLite = _n.ridge
	var mesa: FastNoiseLite = _n.mesa
	var bog: FastNoiseLite = _n.bog
	var rimn: FastNoiseLite = _n.rim
	var edge: FastNoiseLite = _n.edge
	var main_range: FastNoiseLite = _n.range
	var spur: FastNoiseLite = _n.spur
	var bend: FastNoiseLite = _n.bend
	var tor: FastNoiseLite = _n.tor
	var w := PackedFloat32Array()
	w.resize(WorldData.LAND_BIOMES)
	var k := 0
	for j in rows:
		var z := (block * rows + j) * CELL - HALF
		var v := z / HALF
		for i in G:
			var x := i * CELL - HALF
			var u := x / HALF
			# --- biome weights: soft Voronoi over warped anchors
			var pu := u + warp_x.get_noise_2d(x, z) * 0.26
			var pv := v + warp_z.get_noise_2d(x, z) * 0.26
			w.fill(0.0)
			var total := 0.0
			var bog_near := 0.0   # Same field with a much wider falloff, so the land sinks gently towards the swamp.
			var wide := 0.0
			for a in _anchors.size():
				var p := _anchors[a]
				var ad := sqrt((pu - p.x) * (pu - p.x) + (pv - p.y) * (pv - p.y))
				var e := exp(-ad / 0.028)
				var e2 := exp(-ad / 0.11)
				wide += e2
				if _anchor_biome[a] == B.SWAMP:
					bog_near += e2
				w[_anchor_biome[a]] += e
				total += e
			for b in 8:
				w[b] /= maxf(total, 1e-30)
			# --- distance inland (positive) or out to sea (negative), metres
			var c := (0.71 - v) * HALF + coast.get_noise_2d(x, z * 0.6) * 520.0
			# --- boundary wall on the west, north and east sides
			var eu := absf(u + edge.get_noise_2d(x, z) * 0.05)
			var ev := maxf(-(v + edge.get_noise_2d(z + 5000.0, x) * 0.05), 0.0)
			var rm := (pow(pow(eu, 6.0) + pow(ev, 6.0), 1.0 / 6.0) - 0.865) * HALF
			rm += (rimn.get_noise_2d(x * 3.2, z * 3.2) + 0.1) * 42.0   # buttresses and gullies in the wall face
			var land := smoothstep(-45.0, 5.0, c)
			# --- base elevation
			var y: float
			var rg: float
			var hn := hill.get_noise_2d(x, z)
			if c < 0.0:
				y = -minf(-c * 0.05, 30.0) - clampf((-c - 500.0) * 0.05, 0.0, 34.0) + minf(-c * 0.02, 3.0) * hn
				y += smoothstep(0.18, 0.55, island.get_noise_2d(x, z)) * 58.0 * smoothstep(-180.0, -420.0, c)
				rg = 1.0
				if y > 0.0:
					rg = 1.6
			else:
				var inland := clampf(c / 2600.0, 0.0, 1.0)
				var cl := smoothstep(0.05, 0.3, cliff.get_noise_2d(x, z)) * (1.0 - w[B.SWAMP])
				y = minf(c * 0.035, 4.5) + 40.0 * (1.0 - pow(1.0 - inland, 1.6)) + cl * 17.0 * smoothstep(6.0, 40.0, c)
				var ramp := smoothstep(20.0, 420.0, c)
				var rn := roll.get_noise_2d(x, z)
				var low := w[B.SWAMP]
				var knoll := smoothstep(0.30, 0.62, tor.get_noise_2d(x, z))   # scattered steep-sided hills
				var add := w[B.GRASSLAND] * (21.0 * hn + 6.0 * rn + 7.0 + 13.0 * knoll)
				add += w[B.TEMPERATE] * (32.0 * hn + 9.0 * rn + 11.0 + 20.0 * knoll)
				add += w[B.ANCIENT] * (40.0 * hn + 10.0 * rn + 18.0 + 24.0 * knoll)
				add += w[B.DARK] * (30.0 * hn + 15.0 * rn + 20.0 + 18.0 * knoll)
				if w[B.WASTELAND] > 0.01:
					var ms := mesa.get_noise_2d(x, z)
					add += w[B.WASTELAND] * (22.0 + 10.0 * hn + 30.0 * smoothstep(0.06, 0.13, ms) + 26.0 * smoothstep(0.26, 0.32, ms))
				if w[B.MOUNTAIN] > 0.01:
					var gap := 1.0
					for q in _passes:
						gap = minf(gap, smoothstep(0.02, 0.13, absf(pu - q)))
					# Long crests that bend, with spurs that only grow where the main range is already high.
					var bx := x + bend.get_noise_2d(x, z) * 260.0
					var bz := z * 1.5 + bend.get_noise_2d(z + 900.0, x) * 200.0
					var crest := clampf(main_range.get_noise_2d(bx, bz) * 0.5 + 0.5, 0.0, 1.0)
					var rd := clampf(ridge.get_noise_2d(bx, bz) * 0.5 + 0.5, 0.0, 1.0)
					var sp := clampf(spur.get_noise_2d(bx, bz) * 0.5 + 0.5, 0.0, 1.0)
					var mass := crest * crest * 0.62 + rd * 0.38
					add += w[B.MOUNTAIN] * (62.0 + 24.0 * hn + (90.0 + 470.0 * pow(mass, 1.35) + 150.0 * sp * mass) * lerpf(0.05, 1.0, gap))
				if w[B.FROZEN] > 0.01:
					add += w[B.FROZEN] * (78.0 + 34.0 * hn + 9.0 * rn)
				y += add * ramp
				y = 1.5 + (y - 1.5) * (1.0 - 0.88 * smoothstep(0.12, 0.62, bog_near / wide))
				var sw := smoothstep(0.15, 0.7, low)
				y = lerpf(y, 0.55 + 2.3 * bog.get_noise_2d(x, z) + 1.2 * hn, sw)
				rg = 0.9 * w[0] + 1.3 * w[1] + 1.8 * w[2] + 2.2 * w[3] + 0.7 * w[4] + 11.0 * w[5] + 2.0 * w[6] + 5.5 * w[7]
				rg = lerpf(0.5, rg, ramp)
			if rm > -40.0:
				var climb := clampf(rm / 460.0, 0.0, 1.0)
				var rr := clampf(rimn.get_noise_2d(x, z) * 0.5 + 0.5, 0.0, 1.0)
				y += land * (225.0 * smoothstep(0.0, 78.0, rm) + climb * (140.0 + 420.0 * rr))
				rg += land * 9.0 * smoothstep(20.0, 120.0, rm)
				var mt := smoothstep(-40.0, 40.0, rm) * land
				for b in 8:
					w[b] = lerpf(w[b], 1.0 if b == B.MOUNTAIN else 0.0, mt)
			h[k] = y
			r[k] = rg
			m[k] = rm if land > 0.02 else -1000.0
			for b in 8:
				bio[k * 8 + b] = int(w[b] * 255.0 + 0.5)
			k += 1
	_mutex.lock()
	_blocks[block] = {h = h, r = r, m = m, b = bio}
	_mutex.unlock()
