class_name PoiStreamer
extends Node3D
## Builds points of interest and bridges when the player gets near, a little every frame, and reports first visits.

signal discovered(poi: Dictionary)

const LOAD_RANGE := 750.0
const FIND_RANGE := 42.0
const FIND_NEAR := {cache = 7.0, hidden_glen = 24.0, motherlode = 26.0}
const BUDGET_USEC := 2500

var data: WorldData
var found: Dictionary[String, bool] = {}
var _live: Dictionary[String, Node3D] = {}
var _work: Array[PlaceBuilder] = []
var _focus := Vector2.ZERO
var _timer := 0.0
var _wayside: Array[Dictionary] = []


func setup(world: WorldData) -> void:
	data = world
	Footprints.clear()
	_wayside = Wayside.plan(world)
	if not Session.place.is_empty():
		_wayside.append_array(Wayside.wild(world, Session.place, _wayside))
	world.scenery = _wayside.filter(func(w: Dictionary) -> bool: return not w.kind in ["bloom", "stacks"])
	add_child(DoorReach.new())


func set_focus(p: Vector3) -> void:
	_focus = Vector2(p.x, p.z)


## False while something close by is still being put together.
func is_settled() -> bool:
	for b in _work:
		if b.origin.distance_to(_focus) < 220.0:
			return false
	return _timer > 0.0 or not _live.is_empty()


func _process(delta: float) -> void:
	if data == null:
		return
	_timer -= delta
	if _timer <= 0.0:
		_timer = 0.4
		refresh()
	var until := Time.get_ticks_usec() + (30000 if JobQueue.hurry else BUDGET_USEC)
	while not _work.is_empty() and Time.get_ticks_usec() < until:
		_work[0].work(until)
		if _work[0].is_done():
			_work.pop_front()


func refresh() -> void:
	for p in data.pois:
		var d := _focus.distance_to(Vector2(p.x, p.z))
		_stream(p.id, d, 230.0 if p.has("sea") else LOAD_RANGE, _build.bind(p))
		if d < (60.0 if p.type == "settlement" else float(FIND_NEAR.get(p.type, FIND_RANGE))) and not found.has(p.id):
			found[p.id] = true
			discovered.emit(p)
	for i in data.bridges.size():
		var b := data.bridges[i]
		_stream("bridge_%d" % i, _focus.distance_to(Vector2(b.x, b.z)), LOAD_RANGE, _build_bridge.bind(b))
	for w in _wayside:
		_stream(w.id, _focus.distance_to(Vector2(w.x, w.z)), w.reach, _build_wayside.bind(w))
	_work.sort_custom(func(a: PlaceBuilder, b: PlaceBuilder) -> bool: return a.origin.distance_squared_to(_focus) < b.origin.distance_squared_to(_focus))


func _stream(id: String, d: float, reach: float, build: Callable) -> void:
	if d < reach and not _live.has(id):
		var root := Node3D.new()
		root.name = id
		_live[id] = root
		add_child(root)
		build.call(root)
	elif d > reach + 120.0 and _live.has(id):
		var root := _live[id]
		_work = _work.filter(func(b: PlaceBuilder) -> bool: return b.root != root)
		root.queue_free()
		_live.erase(id)


func _build(root: Node3D, p: Dictionary) -> void:
	var b := PlaceBuilder.new(data, root, p.x, p.z, p.rot, hash([data.world_seed, p.id]))
	if p.type == "settlement":
		HomeYard.new(b).build()
	else:
		var l: PlaceLayouts = WildLayouts.new(b) if WildLayouts.knows(p.type) else PlaceLayouts.new(b)
		b.layout = l
		if p.type == "arrival":
			ExpeditionCamp.arrival(b)
		elif p.type == "lode":
			ExpeditionCamp.lode(b, p)
		elif p.has("sea"):
			SeaPlaces.build(b, p.type)
		else:
			l.build(p.type)
	_work.append(b)


func _build_wayside(root: Node3D, w: Dictionary) -> void:
	var b := PlaceBuilder.new(data, root, w.x, w.z, w.rot, hash([data.world_seed, w.id]))
	b.lived_in = false
	Wayside.build(b, w.kind)
	_work.append(b)


## Fits a bridge to the banks: walks out from the middle of the river until the ground is above the flood line.
func _build_bridge(root: Node3D, br: Dictionary) -> void:
	var dir := Vector2(sin(br.rot), cos(br.rot))
	var mid := Vector2(br.x, br.z)
	var ends := PackedFloat32Array([0.0, 0.0])
	for k in 2:
		var s := 1.0 if k == 1 else -1.0
		var d := 2.0
		while d < 24.0 and data.height_at(mid.x + dir.x * s * d, mid.y + dir.y * s * d) < br.level + 1.25:
			d += 0.5
		ends[k] = s * d
	var length := ends[1] - ends[0]
	mid += dir * (ends[0] + ends[1]) * 0.5
	var pick := 10
	for l: int in [16, 24, 36]:
		if length > l * 0.82 / 1.0 and absf(length - l) < absf(length - pick):
			pick = l
	var a := data.height_at(mid.x - dir.x * length * 0.5, mid.y - dir.y * length * 0.5)
	var c := data.height_at(mid.x + dir.x * length * 0.5, mid.y + dir.y * length * 0.5)
	var tilt := Basis(Vector3(dir.y, 0, -dir.x), -atan2(c - a, length))
	var t := Transform3D(tilt * Basis(Vector3.UP, br.rot).scaled_local(Vector3(1, 1, (length + 1.6) / pick)), Vector3(mid.x, (a + c) * 0.5 + 0.05, mid.y))
	ModelSpawner.spawn(root, StringName("bridge_%d" % pick), t, 900.0)
