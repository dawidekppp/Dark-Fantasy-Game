class_name TerrainStreamer
extends Node3D
## Quadtree terrain. Every node is a 64x64 quad patch, so the ground near the player has 1 m detail while
## the whole 8 km world stays visible. A parent patch is kept on screen until all of its children are ready.
## Smallest patches near the player also own a HeightMapShape3D.

const QUADS := 64
const VERTS := QUADS + 1
const MIN_SIZE := 64.0
const COLLISION_RANGE := 110.0

var data: WorldData
var material: ShaderMaterial
var split_factor := 1.35         ## Larger = more detail at distance.

var _jobs := JobQueue.new()
var _nodes: Dictionary[Vector3i, Dictionary] = {}   ## key -> {mesh, heights, body, wanted}
var _pending: Dictionary[Vector3i, bool] = {}
var _visible: Dictionary[Vector3i, bool] = {}
var _focus := Vector2.ZERO
var _indices := PackedInt32Array()
var _timer := 0.0


func setup(world: WorldData, mat: ShaderMaterial) -> void:
	data = world
	material = mat
	_indices = _build_indices()


func set_focus(p: Vector3) -> void:
	_focus = Vector2(p.x, p.z)


## True when everything the current position asks for has been built.
func is_settled() -> bool:
	return _pending.is_empty() and not _nodes.is_empty()


func has_ground_at(p: Vector3) -> bool:
	var k := Vector3i(0, floori(p.x / MIN_SIZE), floori(p.z / MIN_SIZE))
	return _nodes.has(k) and _nodes[k].body != null


func loaded_count() -> int:
	return _nodes.size()


func _process(delta: float) -> void:
	if data == null:
		return
	_jobs.pump(3000)
	_timer -= delta
	if _timer <= 0.0:
		_timer = 0.15
		refresh()


func _exit_tree() -> void:
	_jobs.shutdown()


func refresh() -> void:
	var wanted: Dictionary[Vector3i, bool] = {}
	var show_now: Dictionary[Vector3i, bool] = {}
	var top := 7   # 64 * 2^7 = 8192 m
	for z in range(-1, 1):
		for x in range(-1, 1):
			_collect(Vector3i(top - 1, x, z), wanted, show_now)
	for k in wanted:
		if not _nodes.has(k) and not _pending.has(k):
			_request(k)
	for k: Vector3i in _nodes.keys():
		var n := _nodes[k]
		var vis := show_now.has(k)
		n.mesh.visible = vis
		if not vis and not wanted.has(k):
			_drop(k)
		elif k.x == 0:
			_update_collision(k, n)
	_visible = show_now


func _size(k: Vector3i) -> float:
	return MIN_SIZE * (1 << k.x)


func _distance(k: Vector3i) -> float:
	var s := _size(k)
	var dx := maxf(maxf(k.y * s - _focus.x, _focus.x - (k.y + 1) * s), 0.0)
	var dz := maxf(maxf(k.z * s - _focus.y, _focus.y - (k.z + 1) * s), 0.0)
	return sqrt(dx * dx + dz * dz)


## Walks the tree. Returns true when the area of `k` is fully covered by shown patches.
func _collect(k: Vector3i, wanted: Dictionary[Vector3i, bool], show_now: Dictionary[Vector3i, bool]) -> bool:
	if k.x > 0 and _distance(k) < _size(k) * split_factor * 0.5:
		var parts: Array[Dictionary] = []
		var covered := true
		for i in 4:
			var sub: Dictionary[Vector3i, bool] = {}
			covered = _collect(Vector3i(k.x - 1, k.y * 2 + (i & 1), k.z * 2 + (i >> 1)), wanted, sub) and covered
			parts.append(sub)
		if covered or not _nodes.has(k):
			for p in parts:
				show_now.merge(p)
			return covered
		show_now[k] = true
		return true
	wanted[k] = true
	if _nodes.has(k):
		show_now[k] = true
		return true
	# Zooming out: finer patches stay visible until this one is ready.
	for c: Vector3i in _visible:
		if c.x < k.x and (c.y >> (k.x - c.x)) == k.y and (c.z >> (k.x - c.x)) == k.z and _nodes.has(c):
			show_now[c] = true
	return false


func _request(k: Vector3i) -> void:
	_pending[k] = true
	_jobs.add(_distance(k) + k.x * 40.0, _build.bind(k), _finish.bind(k))


## Worker thread: heights, normals and skirt for one patch.
func _build(k: Vector3i) -> Dictionary:
	var s := _size(k)
	var step := s / QUADS
	var ox := k.y * s
	var oz := k.z * s
	var n := VERTS + 2
	var h := data.fill_heights(ox - step, oz - step, step, n)
	var pos := PackedVector3Array()
	var nor := PackedVector3Array()
	pos.resize(VERTS * VERTS + VERTS * 4)
	nor.resize(pos.size())
	var inner := PackedFloat32Array()
	inner.resize(VERTS * VERTS)
	var i := 0
	var lo := INF
	var hi := -INF
	for z in VERTS:
		var o := (z + 1) * n + 1
		for x in VERTS:
			var y := h[o]
			inner[i] = y
			pos[i] = Vector3(x * step, y, z * step)
			nor[i] = Vector3(h[o - 1] - h[o + 1], 2.0 * step, h[o - n] - h[o + n]).normalized()
			lo = minf(lo, y)
			hi = maxf(hi, y)
			o += 1
			i += 1
	var drop := step * 3.0 + 1.0
	for e in 4:
		for t in VERTS:
			var src: int = [t, QUADS * VERTS + t, t * VERTS, t * VERTS + QUADS][e]
			pos[i] = pos[src] - Vector3(0.0, drop, 0.0)
			nor[i] = nor[src]
			i += 1
	return {pos = pos, nor = nor, heights = inner if k.x == 0 else PackedFloat32Array(), aabb = AABB(Vector3(0, lo - drop, 0), Vector3(s, hi - lo + drop, s))}


func _finish(r: Dictionary, k: Vector3i) -> void:
	_pending.erase(k)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = r.pos
	arrays[Mesh.ARRAY_NORMAL] = r.nor
	arrays[Mesh.ARRAY_INDEX] = _indices
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	m.surface_set_material(0, material)
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.position = Vector3(k.y * _size(k), 0.0, k.z * _size(k))
	mi.visible = false
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if k.x < 3 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	_nodes[k] = {mesh = mi, heights = r.heights, body = null}
	if k.x == 0:
		_update_collision(k, _nodes[k])
	_timer = minf(_timer, 0.03)


func _update_collision(k: Vector3i, n: Dictionary) -> void:
	var near := _distance(k) < COLLISION_RANGE
	if near and n.body == null:
		var shape := HeightMapShape3D.new()
		shape.map_width = VERTS
		shape.map_depth = VERTS
		shape.map_data = n.heights
		var cs := CollisionShape3D.new()
		cs.shape = shape
		var body := StaticBody3D.new()
		body.add_child(cs)
		body.position = Vector3((k.y + 0.5) * MIN_SIZE, 0.0, (k.z + 0.5) * MIN_SIZE)
		add_child(body)
		n.body = body
	elif not near and n.body != null and _distance(k) > COLLISION_RANGE + 40.0:
		n.body.queue_free()
		n.body = null


func _drop(k: Vector3i) -> void:
	var n := _nodes[k]
	n.mesh.queue_free()
	if n.body:
		n.body.queue_free()
	_nodes.erase(k)


func _build_indices() -> PackedInt32Array:
	var idx := PackedInt32Array()
	for z in QUADS:
		for x in QUADS:
			var a := z * VERTS + x
			idx.append_array([a, a + 1, a + VERTS, a + 1, a + VERTS + 1, a + VERTS])
	var base := VERTS * VERTS
	for e in 4:
		for t in QUADS:
			var s0: int = [t, QUADS * VERTS + t, t * VERTS, t * VERTS + QUADS][e]
			var s1: int = [t + 1, QUADS * VERTS + t + 1, (t + 1) * VERTS, (t + 1) * VERTS + QUADS][e]
			var d0 := base + e * VERTS + t
			var d1 := d0 + 1
			if e == 1 or e == 2:
				idx.append_array([s0, s1, d0, s1, d1, d0])
			else:
				idx.append_array([s1, s0, d1, s0, d0, d1])
	return idx
