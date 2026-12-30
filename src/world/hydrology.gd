class_name Hydrology
extends RefCounted
## Drainage simulation on the macro grid: fills depressions, accumulates flow, erodes valleys,
## keeps the large depressions as lakes and traces rivers that always run downhill to a lake or the sea.

const G := WorldData.GRID
const CELL := WorldData.CELL
const HALF := WorldData.HALF
const N := G * G
const BUCKET := 0.25
const RIVER_CELLS := 1300          ## Upstream cells (256 m2 each) needed before a stream becomes a river.
const LAKE_TARGET := 16
const LAKE_MAX_CELLS := 1500
const RIM_CLEARANCE := -70.0       ## Rivers start this far inside the boundary wall so they cannot carve ramps into it.
const NB := [1, -1, G, -G, G + 1, G - 1, -G + 1, -G - 1]

var river_cells := RIVER_CELLS     ## Lower for the small maps of expeditions.
var lake_spacing := 750.0
var lake_target := LAKE_TARGET

var _w: WorldData
var _filled := PackedFloat32Array()
var _to := PackedInt32Array()      ## Downstream cell.
var _order := PackedInt32Array()   ## Cells from outlets upwards.
var _acc := PackedFloat32Array()
var _keep := PackedByteArray()     ## Cells of basins chosen to become lakes.
var _lake_core := PackedInt32Array()


func _init(w: WorldData) -> void:
	_w = w


## Chooses which natural basins survive as lakes, cuts drainage through every other hollow,
## then lowers terrain along flow lines so the land reads as ridges and branching valleys.
func erode() -> void:
	_drain()
	_choose_basins()
	_breach()
	_drain()
	_carve_slopes()
	var h := _w.height
	var out := h.duplicate()
	for i in N:
		var a := _acc[i]
		if a > 5.0 and h[i] > 1.0 and _w.rim[i] < -30.0 and _keep[i] == 0:
			out[i] = maxf(h[i] - minf(log(a) * 1.3, 11.0) * clampf(h[i] / 45.0, 0.0, 1.0), 0.6)
	# Smoothing passes turn the cuts into valleys instead of 16 m trenches.
	for z in range(1, G - 1):
		for x in range(1, G - 1):
			var i := z * G + x
			if _w.rim[i] < -30.0 and h[i] > 1.0:
				h[i] = out[i] * 0.4 + (out[i - 1] + out[i + 1] + out[i - G] + out[i + G]) * 0.15
	_w.height = h
	_drain()
	_breach()


## Rivers and slides limit how steep a slope can stay: the more water a cell collects, the gentler its gradient.
## Walking from the outlets upwards and capping every cell against the one below it (the steady state of
## stream-power erosion) turns noise mountains into branching valleys between sharp crests.
func _carve_slopes() -> void:
	var h := _w.height
	var rim := _w.rim
	var bio := _w.biome
	for i in _order:
		var t := _to[i]
		if t < 0 or _keep[i] == 1 or rim[i] > -30.0 or h[i] < 2.0:
			continue
		var o := i * WorldData.LAND_BIOMES
		var dry := bio[o + WorldData.Biome.WASTELAND] / 255.0
		var steep := lerpf(1.35, 3.2, dry)          # mesas keep their walls
		var step := CELL * (1.0 if absi(i - t) == 1 or absi(i - t) == G else 1.4142)
		var cap := h[t] + step * steep * pow(_acc[i], -0.36)
		if h[i] > cap:
			h[i] = lerpf(cap, h[i], 0.06 + 0.3 * dry)
	_w.height = h


## Marks up to LAKE_TARGET well-spaced basins to keep.
func _choose_basins() -> void:
	_keep.resize(N)
	_keep.fill(0)
	var basins := _basins(1.5)
	basins.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.score > b.score)
	var kept: Array[Dictionary] = []
	for b in basins:
		if kept.size() >= lake_target:
			break
		if b.cells.size() < 22 or b.cells.size() > LAKE_MAX_CELLS or b.deepest < 3.0 or _w.rim_at(b.cx, b.cz) > -90.0:
			continue
		var ok := true
		for k in kept:
			ok = ok and Vector2(k.cx - b.cx, k.cz - b.cz).length() > lake_spacing
		if ok:
			kept.append(b)
			for i: int in b.cells:
				_keep[i] = 1


## Connected areas standing at least `min_depth` below their spill level.
func _basins(min_depth: float) -> Array[Dictionary]:
	var h := _w.height
	var seen := PackedByteArray()
	seen.resize(N)
	var res: Array[Dictionary] = []
	for s in N:
		if seen[s] == 1 or _filled[s] - h[s] < min_depth:
			continue
		var cells := PackedInt32Array([s])
		seen[s] = 1
		var k := 0
		var level := INF
		var deepest := 0.0
		var cx := 0.0
		var cz := 0.0
		while k < cells.size():
			var i := cells[k]
			k += 1
			level = minf(level, _filled[i])
			deepest = maxf(deepest, _filled[i] - h[i])
			cx += i % G
			cz += i / G
			for d: int in NB:
				var q := i + d
				if q >= 0 and q < N and seen[q] == 0 and _filled[q] - h[q] >= min_depth and absi(q % G - i % G) <= 1:
					seen[q] = 1
					cells.append(q)
		res.append({cells = cells, level = level, deepest = deepest, cx = cx / cells.size() * CELL - HALF, cz = cz / cells.size() * CELL - HALF,
			score = minf(cells.size(), 420.0) * minf(deepest, 14.0)})
	return res


## Cuts an outlet through the rim of every hollow that is not a chosen lake.
func _breach() -> void:
	var h := _w.height
	for i in N:
		if h[i] < 0.25 or _keep[i] == 1 or _to[i] < 0 or h[_to[i]] < h[i]:
			continue
		var pit := true
		for d: int in NB:
			var q := i + d
			if q >= 0 and q < N and h[q] < h[i]:
				pit = false
				break
		if not pit:
			continue
		var y := h[i]
		var c := _to[i]
		while c >= 0 and h[c] >= y and h[c] >= 0.25:
			y = maxf(y - 0.02, 0.3)
			h[c] = y
			c = _to[c]
	_w.height = h


func build_water() -> void:
	_drain()
	_find_lakes()
	_trace_rivers()


## Priority flood from the sea with a bucket queue, then steepest-descent flow accumulation.
func _drain() -> void:
	var h := _w.height
	_filled = h.duplicate()
	_to.resize(N)
	_to.fill(-1)
	_order = PackedInt32Array()
	var closed := PackedByteArray()
	closed.resize(N)
	var lo := -120.0
	var buckets: Array[PackedInt32Array] = []
	buckets.resize(6400)
	for i in buckets.size():
		buckets[i] = PackedInt32Array()
	for i in N:
		if h[i] < 0.25:
			closed[i] = 1
			_order.append(i)
			for d: int in NB:
				var q := i + d
				if q >= 0 and q < N and h[q] >= 0.25:
					buckets[int((h[i] - lo) / BUCKET)].append(i)
					break
	var b := 0
	while b < buckets.size():
		if buckets[b].is_empty():
			b += 1
			continue
		var list := buckets[b]
		buckets[b] = PackedInt32Array()
		var next := 6399
		for i in list:
			if h[i] >= 0.25:
				_order.append(i)
			var cx := i % G
			var fi := _filled[i]
			for d: int in NB:
				var q := i + d
				if q < 0 or q >= N or closed[q] == 1 or absi(q % G - cx) > 1:
					continue
				closed[q] = 1
				_to[q] = i
				var f := maxf(h[q], fi + 0.008)
				_filled[q] = f
				# Hollows are explored lowest ground first, so breached outlets follow natural channels.
				var key := clampi(int((h[q] - lo) / BUCKET), 0, 6399)
				buckets[key].append(q)
				next = mini(next, key)
		b = mini(b, next)
	# Prefer true steepest descent, but only towards cells drained earlier so the graph stays acyclic.
	var rank := PackedInt32Array()
	rank.resize(N)
	for k in _order.size():
		rank[_order[k]] = k
	for i in _order:
		if h[i] < 0.25:
			continue
		var fi := _filled[i]
		var best := 0.4
		var cx := i % G
		for k in 8:
			var q: int = i + NB[k]
			if q < 0 or q >= N or absi(q % G - cx) > 1:
				continue
			var drop := (fi - _filled[q]) * (1.0 if k < 4 else 0.7071)
			if drop > best and rank[q] < rank[i]:
				best = drop
				_to[i] = q
	_acc.resize(N)
	_acc.fill(1.0)
	for k in range(_order.size() - 1, -1, -1):
		var i := _order[k]
		if _to[i] >= 0:
			_acc[_to[i]] += _acc[i]


func _find_lakes() -> void:
	var h := _w.height
	var lake := PackedInt32Array()
	lake.resize(N)
	lake.fill(-1)
	for b in _basins(0.6):
		if b.cells.size() < 16 or b.deepest < 1.8 or b.cells.size() > LAKE_MAX_CELLS or _w.rim_at(b.cx, b.cz) > -60.0:
			continue
		for i: int in b.cells:
			lake[i] = _w.lakes.size()
			h[i] = b.level - minf((b.level - h[i]) * 1.5 + 0.4, 28.0)
		_w.lakes.append({level = b.level, cells = b.cells.size(), cx = b.cx, cz = b.cz, frozen = _w.biome_weight(b.cx, b.cz, WorldData.Biome.FROZEN) > 0.5 or b.level > 290.0})
	# Small hollows are filled in; they would only look like puddle-shaped noise.
	for i in N:
		if lake[i] < 0 and h[i] >= 0.25:
			h[i] = _filled[i]
	var grown := lake.duplicate()
	for z in range(1, G - 1):
		for x in range(1, G - 1):
			var i := z * G + x
			if lake[i] >= 0:
				for d: int in NB:
					if grown[i + d] < 0:
						grown[i + d] = lake[i]
	_w.height = h
	_w.lake_id = grown
	_lake_core = lake


func _is_river(i: int) -> bool:
	return _acc[i] >= river_cells and _lake_core[i] < 0 and _w.height[i] >= 0.25 and _w.rim[i] < RIM_CLEARANCE


func _trace_rivers() -> void:
	var fed := PackedByteArray()
	fed.resize(N)
	for i in N:
		if _to[i] >= 0 and _is_river(i):
			fed[_to[i]] = 1
	var heads: Array[int] = []
	for i in N:
		if _is_river(i) and fed[i] == 0:
			heads.append(i)
	heads.sort_custom(func(a: int, b: int) -> bool: return _acc[a] > _acc[b])
	var used := {}   # cell -> [x, z, level] of the river already there
	for head in heads:
		var pts: Array[Vector4] = []   # x z level half
		var i := head
		var level := _filled[head] - 0.9
		for d: int in NB:   # Start inside the lake that feeds this river, if any.
			if _lake_core[clampi(head + d, 0, N - 1)] >= 0 and _to[head + d] == head:
				var l: float = _w.lakes[_lake_core[head + d]].level
				level = minf(level, l)
				pts.append(_pt(head + d, l, _acc[head]))
				break
		var joined := false
		while i >= 0:
			if used.has(i):
				pts.append(used[i])
				joined = true
				break
			if _lake_core[i] >= 0:
				pts.append(_pt(i, minf(level, _w.lakes[_lake_core[i]].level), _acc[i]))
				break
			if _w.height[i] < 0.25:
				pts.append(_pt(i, 0.0, _acc[i]))
				if _to[i] >= 0:
					pts.append(_pt(_to[i], -0.05, _acc[i]))
				break
			level = maxf(minf(level, _filled[i] - 0.9), 0.02)
			pts.append(_pt(i, level, _acc[i]))
			i = _to[i]
		if pts.size() < 6:
			continue
		var smooth := _smooth(pts)
		i = head
		for p in smooth:
			var c := clampi(roundi((p.y + HALF) / CELL), 0, G - 1) * G + clampi(roundi((p.x + HALF) / CELL), 0, G - 1)
			used[c] = p
		var k := 0
		while i >= 0 and k < pts.size() and not (joined and used.has(i) and k > 0 and used[i] == pts[-1]):
			if not used.has(i):
				used[i] = _closest(smooth, i)
			i = _to[i]
			k += 1
		_store(smooth)
	_carve_valleys()


func _pt(i: int, level: float, acc: float) -> Vector4:
	return Vector4(i % G * CELL - HALF, i / G * CELL - HALF, level, clampf(1.4 + 0.034 * sqrt(acc), 2.4, 11.0))


func _closest(line: Array[Vector4], i: int) -> Vector4:
	var x := i % G * CELL - HALF
	var z := i / G * CELL - HALF
	var best := line[0]
	var bd := INF
	for p in line:
		var d := (p.x - x) * (p.x - x) + (p.y - z) * (p.y - z)
		if d < bd:
			bd = d
			best = p
	return best


## Grid paths are zig-zags: average them, then resample with Catmull-Rom.
func _smooth(pts: Array[Vector4]) -> Array[Vector4]:
	for pass_i in 3:
		var src: Array[Vector4] = pts.duplicate()
		for i in range(1, pts.size() - 1):
			var p := src[i - 1] * 0.25 + src[i] * 0.5 + src[i + 1] * 0.25
			pts[i] = Vector4(p.x, p.y, src[i].z, p.w)
	var out: Array[Vector4] = []
	for i in range(0, pts.size() - 1):
		var a := pts[maxi(i - 1, 0)]
		var b := pts[i]
		var c := pts[i + 1]
		var d := pts[mini(i + 2, pts.size() - 1)]
		for s in 2:
			var t := s * 0.5
			var p := 0.5 * ((2.0 * b) + (c - a) * t + (2.0 * a - 5.0 * b + 4.0 * c - d) * t * t + (3.0 * b - a - 3.0 * c + d) * t * t * t)
			out.append(Vector4(p.x, p.y, lerpf(b.z, c.z, t), p.w))
	out.append(pts[-1])
	for i in range(1, out.size()):   # Water never runs uphill.
		out[i].z = minf(out[i].z, out[i - 1].z)
	return out


func _store(line: Array[Vector4]) -> void:
	var a := PackedFloat32Array()
	for p in line:
		a.append_array([p.x, p.y, p.z, p.w])
	_w.rivers.append(a)


## Opens a valley around each river in the macro height map and records river proximity.
func _carve_valleys() -> void:
	var prox := PackedByteArray()
	prox.resize(N)
	var h := _w.height
	for line in _w.rivers:
		for k in range(0, line.size(), 4):
			var x := line[k]
			var z := line[k + 1]
			var level := line[k + 2]
			var half := line[k + 3]
			var gx := roundi((x + HALF) / CELL)
			var gz := roundi((z + HALF) / CELL)
			for j in range(maxi(gz - 6, 0), mini(gz + 7, G)):
				for i in range(maxi(gx - 6, 0), mini(gx + 7, G)):
					var o := j * G + i
					var d := Vector2(i * CELL - HALF - x, j * CELL - HALF - z).length() - half
					prox[o] = maxi(prox[o], int(clampf(1.0 - d / 34.0, 0.0, 1.0) * 255.0))
					if _lake_core[o] < 0 and h[o] > 0.25 and d < 92.0:
						h[o] = minf(h[o], level + 1.0 + maxf(d - 8.0, 0.0) * 0.26 + pow(maxf(d - 40.0, 0.0) * 0.12, 2.0))
	_w.height = h
	_w.river_prox = prox
