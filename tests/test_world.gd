extends Node
## godot --headless res://tests/test_world.tscn -- [seed ...]    Checks on generated worlds. Exit code = number of failures.

const STEP := 8.0
var _fails := 0


func _ready() -> void:
	var seeds: Array[int] = []
	for a in OS.get_cmdline_user_args():
		if a.is_valid_int():
			seeds.append(int(a))
	if seeds.is_empty():
		seeds = [1, 7]
	for s in seeds:
		_check_seed(s)
	print("RESULT %d failures" % _fails)
	get_tree().quit(_fails)


func _expect(ok: bool, what: String) -> void:
	print("%s  %s" % ["ok  " if ok else "FAIL", what])
	if not ok:
		_fails += 1


func _check_seed(s: int) -> void:
	print("--- seed %d" % s)
	var w := WorldGenerator.new().generate(s)
	var w2 := WorldGenerator.new().generate(s)
	_expect(w.height == w2.height and w.biome == w2.biome and w.rivers == w2.rivers and w.pois == w2.pois, "same seed gives an identical world")
	# Batch and point height queries must agree or props would float.
	var worst := 0.0
	for origin: Vector2 in [Vector2(w.settlement.x, w.settlement.z), Vector2(500, -1800), Vector2(-3000, 900), Vector2(100, 3000)]:
		var g := w.fill_heights(origin.x, origin.y, 1.0, 40)
		for i in 1600:
			worst = maxf(worst, absf(g[i] - w.height_at(origin.x + i % 40, origin.y + i / 40)))
	_expect(worst < 0.01, "fill_heights matches height_at (worst %.4f m)" % worst)
	var seen := {}
	for z in range(-3600, 3900, 60):
		for x in range(-3500, 3500, 60):
			if w.rim_at(x, z) < 0.0:
				seen[w.biome_at(x, z)] = seen.get(w.biome_at(x, z), 0) + 1
	_expect(seen.size() == 10, "all 10 biomes present: %s" % seen)
	var uphill := 0
	for line in w.rivers:
		for i in range(4, line.size(), 4):
			if line[i + 2] > line[i - 2] + 0.001:
				uphill += 1
	_expect(uphill == 0, "%d rivers, none flows uphill" % w.rivers.size())
	_expect(w.lakes.size() >= 4, "%d lakes" % w.lakes.size())
	_expect(w.pois.size() >= 28, "%d points of interest" % w.pois.size())
	_flood(w)


## Walks and swims everywhere the player could from the settlement; the boundary must hold.
func _flood(w: WorldData) -> void:
	var n := int(WorldData.SIZE / STEP)
	var blocks := 32
	var parts: Array = []
	parts.resize(blocks)
	var rows := n / blocks
	var m := Mutex.new()
	var g := WorkerThreadPool.add_group_task(func(b: int) -> void:
		var h := PackedFloat32Array()
		for j in rows:
			for i in n:
				h.append(w.height_at((i + 0.5) * STEP - 4096.0, (b * rows + j + 0.5) * STEP - 4096.0))
		m.lock()
		parts[b] = h
		m.unlock(), blocks)
	WorkerThreadPool.wait_for_group_task_completion(g)
	var h := PackedFloat32Array()
	for p: PackedFloat32Array in parts:
		h.append_array(p)
	var start := int((w.settlement.z + 4096.0) / STEP) * n + int((w.settlement.x + 4096.0) / STEP)
	var seen := PackedByteArray()
	seen.resize(n * n)
	seen[start] = 1
	var q := PackedInt32Array([start])
	var k := 0
	var limit := tan(deg_to_rad(47.0)) * STEP
	var escaped := 0
	var from := PackedInt32Array()
	from.resize(n * n)
	var highest := 0.0
	var highest_at := 0
	var edge := int((4096.0 - Player.EDGE - 160.0) / STEP)
	while k < q.size():
		var i := q[k]
		k += 1
		var x := i % n
		var z := i / n
		if x < 2 or z < 2 or x >= n - 2 or z >= n - 2:
			escaped += 1
			continue
		for d: int in [1, -1, n, -n]:
			var o := i + d
			if seen[o] == 1:
				continue
			var a := maxf(h[i], -1.3)
			var b := maxf(h[o], -1.3)
			# The controller slides off anything steeper than 46 degrees, whatever direction it is approached from.
			if b - a > limit or (b > a and Vector2(h[o + 1] - h[o - 1], h[o + n] - h[o - n]).length() > limit * 2.0):
				continue
			# Open sea beyond the current line is closed.
			if h[o] < 0.0 and (o % n < edge or o % n > n - edge or o / n > n - edge):
				continue
			seen[o] = 1
			from[o] = i
			q.append(o)
			var rx := (o % n + 0.5) * STEP - 4096.0
			var rz := (o / n + 0.5) * STEP - 4096.0
			if h[o] > 0.0 and w.rim_at(rx, rz) > 20.0:
				# How far up the wall this is: height here against the crest straight outward from it.
				var out := (1 if rx > 0.0 else -1) if absf(rx) > -rz else -n
				var steps := (n - 1 - o % n if rx > 0.0 else o % n) if absf(rx) > -rz else o / n
				var crest := h[o]
				for s in steps:
					crest = maxf(crest, h[o + out * s])
				var share := h[o] / crest
				if share > highest:
					highest = share
					highest_at = o
	_expect(escaped == 0, "nobody walks off the edge of the world (%d leaks)" % escaped)
	if highest > 0.7:
		_trace(w, highest_at, from, n)
	_expect(highest < 0.7, "the boundary wall cannot be climbed (highest foothold %.0f %% of the crest, at %.0f m)" % [highest * 100.0, h[highest_at]])
	var reach := {}
	for z in range(4, n, 12):
		for x in range(4, n, 12):
			if seen[z * n + x] == 1:
				reach[w.biome_at(x * STEP - 4096.0, z * STEP - 4096.0)] = true
	_expect(reach.size() == 10, "every biome can be reached on foot or by swimming (%d of 10)" % reach.size())
	var lost: Array[String] = []
	for place in w.pois:
		var p := place.duplicate()
		if p.type.begins_with("cave") or p.type == "mine":   # The ground in front of the mouth; tests/test_places walks inside.
			p.x += sin(p.rot) * (18.0 if p.type != "mine" else 24.0)
			p.z += cos(p.rot) * (18.0 if p.type != "mine" else 24.0)
		if seen[int((p.z + 4096.0) / STEP) * n + int((p.x + 4096.0) / STEP)] == 0:
			var near := 999.0
			for dz in range(-12, 13):
				for dx in range(-12, 13):
					var o := (int((p.z + 4096.0) / STEP) + dz) * n + int((p.x + 4096.0) / STEP) + dx
					if o >= 0 and o < seen.size() and seen[o] == 1:
						near = minf(near, Vector2(dx, dz).length() * STEP)
			lost.append("%s at %.0f, %.0f, nearest walkable ground %.0f m away" % [p.id, p.x, p.z, near])
	_expect(lost.is_empty(), "every point of interest can be reached %s" % str(lost))


## Prints the route that first got past the wall, to make leaks easy to fix.
func _trace(w: WorldData, cell: int, from: PackedInt32Array, n: int) -> void:
	for i in 26:
		var x := (cell % n + 0.5) * STEP - 4096.0
		var z := (cell / n + 0.5) * STEP - 4096.0
		print("      leak %6.0f %6.0f  h %6.1f  rim %6.1f" % [x, z, w.height_at(x, z), w.rim_at(x, z)])
		cell = from[cell]
