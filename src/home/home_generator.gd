class_name HomeGenerator
extends RefCounted
## The player's own land: a quiet valley closed in by mountains, one road through it, a brook and a pond, woods around
## a meadow. Same WorldData as an expedition, but small and always the same for a seed.

const G := WorldData.GRID
const CELL := WorldData.CELL
const HALF := WorldData.HALF
const B := WorldData.Biome
const RADIUS := 330.0              ## Foot of the mountains around the valley.
const LEVEL := 60.0                ## Height of the meadow.
const ROAD_Z := 13.0               ## The road passes this far south of the middle; the shop stands north of it.
const PASS := 300.0                ## Where the road enters the pass and the land ends for walkers.

var _seed := 1
var _hill := FastNoiseLite.new()
var _edge := FastNoiseLite.new()
var _ridge := FastNoiseLite.new()
var _side := 1.0                   ## Brook in the east or in the west.
var pond := Vector2.ZERO


func generate(world_seed: int, report := Callable()) -> WorldData:
	_seed = world_seed
	var w := WorldData.new()
	w.world_seed = world_seed
	w.settlement_flat = 44.0
	w.settlement_blend = 46.0
	w.setup_noise()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([world_seed, "home"])
	_side = 1.0 if rng.randf() < 0.5 else -1.0
	pond = Vector2(_side * rng.randf_range(118.0, 135.0), rng.randf_range(88.0, 108.0))
	for e: Array in [[_hill, 190.0, 3, 11], [_edge, 260.0, 3, 12], [_ridge, 300.0, 5, 13]]:
		var n: FastNoiseLite = e[0]
		n.seed = world_seed + e[3]
		n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		n.frequency = 1.0 / e[1]
		n.fractal_octaves = e[2]
	_ridge.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	_say(report, 0.05, "Raising the hills around your valley")
	_brook(w, rng)
	_land(w)
	_say(report, 0.6, "Filling the pond")
	w.build_river_index()
	w.settlement = Vector3(0, LEVEL, 0)
	w.settlement_rot = 0.0
	w.pois.append({id = "settlement", type = "settlement", name = "Your land", x = 0.0, z = 0.0, rot = 0.0, scale = 1.0})
	_say(report, 0.8, "Wearing down the old road")
	_road(w)
	_say(report, 1.0, "Home")
	return w


func _say(report: Callable, f: float, msg: String) -> void:
	if report.is_valid():
		report.call(f, msg)


static func road_z(x: float, s: int) -> float:
	return ROAD_Z + smoothstep(45.0, 160.0, absf(x)) * (26.0 * sin(x * 0.011 + float(s % 7)) + 8.0 * sin(x * 0.031))


## From the northern slopes past the property into the pond.
func _brook(w: WorldData, rng: RandomNumberGenerator) -> void:
	var pts: Array[Vector2] = [Vector2(_side * 150.0, -340.0), Vector2(_side * 128.0, -250.0), Vector2(_side * 142.0, -165.0), Vector2(_side * 112.0, -85.0), Vector2(_side * 118.0, -20.0), Vector2(_side * 108.0, 45.0), pond]
	var line := PackedVector2Array()
	for p in pts:
		line.append(p + Vector2(rng.randf_range(-9, 9), 0))
	for k in 3:
		var out := PackedVector2Array([line[0]])
		for i in line.size() - 1:
			out.append(line[i].lerp(line[i + 1], 0.25))
			out.append(line[i].lerp(line[i + 1], 0.75))
		out.append(line[-1])
		line = out
	var river := PackedFloat32Array()
	for i in line.size():
		var t := float(i) / (line.size() - 1)
		river.append_array([line[i].x, line[i].y, lerpf(LEVEL + 24.0, LEVEL - 2.6, pow(t, 0.42)), lerpf(1.3, 2.7, t)])
	w.rivers.append(river)


func _land(w: WorldData) -> void:
	var n := G * G
	w.height.resize(n)
	w.rough.resize(n)
	w.rim.resize(n)
	w.lake_id.resize(n)
	w.lake_id.fill(-1)
	w.river_prox.resize(n)
	w.biome.resize(n * WorldData.LAND_BIOMES)
	var line := w.rivers[0]
	var pond_level := LEVEL - 2.6
	var cells := 0
	for j in G:
		var z := j * CELL - HALF
		for i in G:
			var x := i * CELL - HALF
			var o := j * G + i
			var d := sqrt(x * x + z * z)
			var bo := o * WorldData.LAND_BIOMES
			if d > 1500.0:   # Behind the mountains, never seen.
				w.height[o] = 330.0
				w.rough[o] = 6.0
				w.rim[o] = 900.0
				w.biome[bo + B.MOUNTAIN] = 255
				continue
			var hn := _hill.get_noise_2d(x, z)
			var en := _edge.get_noise_2d(x, z)
			var rm := d - RADIUS + en * 95.0
			var climb := maxf(rm, 0.0)
			var y := LEVEL + hn * lerpf(2.0, 13.0, smoothstep(60.0, 230.0, d)) + 6.0 * smoothstep(110.0, 300.0, d)
			var peak := clampf(_ridge.get_noise_2d(x, z) * 0.5 + 0.5, 0.0, 1.0)
			var rise := 95.0 * smoothstep(0.0, 110.0, climb) + 170.0 * smoothstep(60.0, 420.0, climb) * (0.45 + 0.9 * peak)
			# The road leaves through two narrow passes.
			var gap := smoothstep(10.0, 75.0, absf(z - road_z(x, _seed)))
			y += rise * lerpf(0.05 + 0.5 * smoothstep(PASS + 120.0, PASS + 420.0, absf(x)), 1.0, gap)
			var half := 1e9
			for k in range(0, line.size(), 4):
				var rd := Vector2(line[k] - x, line[k + 1] - z).length() - line[k + 3]
				if rd < half:
					half = rd
					if rd < 80.0:
						y = minf(y, line[k + 2] + 1.0 + maxf(rd - 8.0, 0.0) * 0.3 + pow(maxf(rd - 30.0, 0.0) * 0.14, 2.0))
			w.river_prox[o] = int(clampf(1.0 - half / 30.0, 0.0, 1.0) * 255.0)
			var pd := Vector2(x - pond.x, (z - pond.y) * 1.25).length() + en * 9.0
			if pd < 95.0:
				y = lerpf(pond_level - 4.5 * (1.0 - smoothstep(10.0, 44.0, pd)) + 1.6 * smoothstep(38.0, 60.0, pd), y, smoothstep(52.0, 95.0, pd))
			if pd < 62.0:
				w.lake_id[o] = 0
				cells += 1
			w.height[o] = y
			w.rim[o] = rm
			var wild := smoothstep(78.0, 165.0, d + hn * 38.0)
			var rock := smoothstep(25.0, 90.0, rm)
			var dark := smoothstep(90.0, 230.0, -z + en * 70.0) * wild
			w.rough[o] = lerpf(lerpf(0.35, 1.5, wild), 9.0, rock)
			var parts := {B.GRASSLAND: (1.0 - wild) * (1.0 - rock), B.TEMPERATE: wild * (1.0 - dark * 0.75) * (1.0 - rock), B.DARK: wild * dark * 0.75 * (1.0 - rock), B.MOUNTAIN: rock}
			for b: int in parts:
				w.biome[bo + b] = int(parts[b] * 255.0 + 0.5)
	w.lakes.append({level = pond_level, cells = cells, cx = pond.x, cz = pond.y, frozen = false})


func _road(w: WorldData) -> void:
	var net := RoadNetwork.new(w)
	var line := PackedVector2Array()
	var x := -(PASS + 330.0)
	while x <= PASS + 330.0:
		line.append(Vector2(x, road_z(x, _seed)))
		x += 9.0
	w.roads.append(line)
	# The path from the road to the shop door.
	w.roads.append(PackedVector2Array([Vector2(0.4, road_z(0, _seed)), Vector2(-0.5, 4.0), Vector2(0.2, -5.0), Vector2(0.0, -11.0)]))
	net.finish()
