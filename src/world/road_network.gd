class_name RoadNetwork
extends RefCounted
## Connects the settlement with places people would travel to. Routes come from a grid search that dislikes
## slopes and water and likes roads that already exist, so branches share a trunk. Output goes to WorldData:
## smoothed centre lines, a distance field for ground, plants and gameplay, and bridges where a road meets a river.

const STEP := 32.0
const N := 256
## Place types that have a road to them. Everything else has to be found on foot.
const LINKED := ["farmstead", "watchtower", "hamlet", "merchant_camp", "camp", "ruin_arch", "ruin_tower", "shrine", "battlefield", "graveyard", "castle", "lost_village", "lighthouse", "mine", "aqueduct"]
const MAX_LINK := 2300.0
const GATES := [0.62, 2.55, 4.45]   ## Gate directions in the settlement's own space, radians.
const GATE_RADIUS := 66.0
## Lane bends inside the walls, from the square outwards (settlement space).
const LANES := [[Vector2(11.5, 8.2), Vector2(27.0, 17.6)], [Vector2(-11.5, 8.5), Vector2(-30.0, 21.0)], [Vector2(-8.6, -9.5), Vector2(-11.8, -27.0), Vector2(-14.5, -45.0)]]

const BRIDGE_REACH := 24.0          ## Farthest a bank may lie from the middle of the river.

var _w: WorldData
var _grid := AStarGrid2D.new()


func _init(w: WorldData) -> void:
	_w = w


static func gate_position(w: WorldData, i: int, radius := GATE_RADIUS) -> Vector2:
	return Vector2(w.settlement.x, w.settlement.z) + Vector2(cos(GATES[i]), sin(GATES[i])).rotated(-w.settlement_rot) * radius


static func home_of(w: WorldData) -> Vector2:
	return Vector2(w.settlement.x, w.settlement.z)


func build() -> void:
	_prepare_grid()
	var home := Vector2(_w.settlement.x, _w.settlement.z)
	var open: Array[Dictionary] = []
	for p in _w.pois:
		if p.type in LINKED:
			open.append(p)
	var linked: Array[Vector2] = [home]
	while not open.is_empty():
		# Grow the network by the place that is closest to it.
		var best := INF
		var pick := -1
		var from := home
		for i in open.size():
			var q := Vector2(open[i].x, open[i].z)
			for l in linked:
				var d := q.distance_to(l)
				if d < best:
					best = d
					pick = i
					from = l
		var target := Vector2(open[pick].x, open[pick].z)
		open.remove_at(pick)
		if best > MAX_LINK:
			break
		if _connect(from, target, from == home):
			linked.append(target)
	_rasterise()
	_find_bridges()


## For generators that draw their own roads: ground, plants and bridges follow the lines in WorldData.roads.
func finish() -> void:
	_rasterise()
	_find_bridges()


func _cell(p: Vector2) -> Vector2i:
	return Vector2i(((p + Vector2.ONE * WorldData.HALF) / STEP).floor()).clampi(0, N - 1)


func _prepare_grid() -> void:
	_grid.region = Rect2i(0, 0, N, N)
	_grid.cell_size = Vector2.ONE * STEP
	_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_AT_LEAST_ONE_WALKABLE
	_grid.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_grid.update()
	var h := _w.height
	const G := WorldData.GRID
	for j in N:
		for i in N:
			var o := (j * 2 + 1) * G + i * 2 + 1
			var id := Vector2i(i, j)
			if h[o] < 1.6 or _w.lake_id[o] >= 0 or _w.rim[o] > -60.0:
				_grid.set_point_solid(id)
				continue
			var slope := maxf(absf(h[o + 1] - h[o - 1]), absf(h[o + G] - h[o - G])) / 32.0
			_grid.set_point_weight_scale(id, 1.0 + slope * slope * 90.0 + (7.0 if _w.river_prox[o] > 170 else 0.0) + _w.biome[o * WorldData.LAND_BIOMES + WorldData.Biome.SWAMP] / 90.0)


func _connect(from: Vector2, to: Vector2, from_home: bool) -> bool:
	var line := PackedVector2Array()
	var start := from
	if from_home:
		var gate := 0
		for i in GATES.size():
			if gate_position(_w, i).distance_to(to) < gate_position(_w, gate).distance_to(to):
				gate = i
		for v: Vector2 in LANES[gate]:
			line.append(home_of(_w) + v.rotated(-_w.settlement_rot))
		line.append(gate_position(_w, gate))
		start = gate_position(_w, gate, GATE_RADIUS + 34.0)
	var a := _cell(start)
	var b := _cell(to)
	for c: Vector2i in [a, b]:
		_grid.set_point_solid(c, false)
	var path := _grid.get_id_path(a, b)
	if path.size() < 2:
		return false
	line.append(start)
	for i in range(1, path.size() - 1):
		_grid.set_point_weight_scale(path[i], minf(_grid.get_point_weight_scale(path[i]), 0.35))
		if i % 2 == 0 or i == path.size() - 2:
			var j := Vector2(hash(path[i]) % 1000, hash(path[i] * 7) % 1000) / 1000.0 - Vector2(0.5, 0.5)
			line.append((Vector2(path[i]) + Vector2(0.5, 0.5) + j * 0.35) * STEP - Vector2.ONE * WorldData.HALF)
	# Stop just short of the middle of the place.
	line.append(to + (line[-1] - to).normalized() * 9.0)
	for k in 3:
		line = _smooth(line)
	_w.roads.append(line)
	return true


## One round of Chaikin corner cutting, end points kept.
func _smooth(l: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array([l[0]])
	for i in l.size() - 1:
		if i > 0:
			out.append(l[i].lerp(l[i + 1], 0.25))
		if i < l.size() - 2:
			out.append(l[i].lerp(l[i + 1], 0.75))
	out.append(l[-1])
	return out


func _rasterise() -> void:
	const RN := WorldData.ROAD_N
	const REACH := WorldData.ROAD_REACH
	const TEXEL := WorldData.SIZE / RN
	var f := PackedByteArray()
	f.resize(RN * RN * 2)
	f.fill(255)
	for line in _w.roads:
		for i in line.size() - 1:
			var a := line[i]
			var ab := line[i + 1] - a
			var len2 := maxf(ab.length_squared(), 0.01)
			var lo := Vector2i(((a.min(line[i + 1]) + Vector2.ONE * (WorldData.HALF - REACH)) / TEXEL).floor()).clampi(0, RN - 1)
			var hi := Vector2i(((a.max(line[i + 1]) + Vector2.ONE * (WorldData.HALF + REACH)) / TEXEL).ceil()).clampi(0, RN - 1)
			for z in range(lo.y, hi.y + 1):
				for x in range(lo.x, hi.x + 1):
					var p := Vector2((x + 0.5) * TEXEL - WorldData.HALF, (z + 0.5) * TEXEL - WorldData.HALF) - a
					var d := (p - ab * clampf(p.dot(ab) / len2, 0.0, 1.0)).length()
					var v := int(d / REACH * 255.0)
					var o := (z * RN + x) * 2
					if v < f[o]:
						f[o] = v
						f[o + 1] = int(clampf(128.0 + signf(ab.cross(p)) * d / REACH * 127.0, 0.0, 255.0))
	_w.road_field = f


func _find_bridges() -> void:
	for line in _w.roads:
		var inside := false
		var enter := Vector2.ZERO
		var last := Vector2.ZERO
		var level := 0.0
		for i in line.size() - 1:
			for s in 4:
				var p := line[i].lerp(line[i + 1], s / 4.0)
				var r := _w.river_at(p.x, p.y)
				var wet := r.x < r.z * 0.5
				if wet and not inside:
					enter = p
					level = r.y
				elif inside and not wet:
					_add_bridge(enter, last, level)
				if wet:
					last = p
				inside = wet


## Over the middle of the water, turned to the shortest dry crossing near the line of the road.
func _add_bridge(from: Vector2, to: Vector2, level: float) -> void:
	var mid := (from + to) * 0.5
	for q in _w.bridges:
		if Vector2(q.x, q.z).distance_to(mid) < 26.0:
			return
	var along := (to - from).angle() if from.distance_to(to) > 0.5 else 0.0
	var best := INF
	var pick := Vector2.ZERO
	var span := Vector2.ZERO
	for k in range(-6, 7):
		var d := Vector2.from_angle(along + k * PI / 12.0)
		var a := _bank(mid, -d, level)
		var b := _bank(mid, d, level)
		var cost := a + b + absi(k) * 1.2 + (40.0 if maxf(a, b) > BRIDGE_REACH - 1.0 else 0.0)
		if cost < best:
			best = cost
			pick = d
			span = Vector2(a, b)
	mid += pick * (span.y - span.x) * 0.5
	_w.bridges.append({x = mid.x, z = mid.y, rot = atan2(pick.x, pick.y), length = span.x + span.y, level = level})


## Metres from the middle of the river to ground above the flood line.
func _bank(mid: Vector2, dir: Vector2, level: float) -> float:
	var t := 2.0
	while t < BRIDGE_REACH and _w.height_at(mid.x + dir.x * t, mid.y + dir.y * t) < level + 1.25:
		t += 0.5
	return t

