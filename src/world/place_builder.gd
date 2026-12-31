class_name PlaceBuilder
extends RefCounted
## Builds one place (settlement, ruin, camp ...) piece by piece, so that walking towards it never stops the game.
## Layout code calls put(), many() and after(); work() then does as much as fits in the given time.

## Besides the buildings, these keep grass away from their floors.
const ROOFED: Array[StringName] = [&"temple_base", &"cave_rock", &"cave_ice", &"cave_sea", &"cabin", &"cabin_ruin", &"house_burned", &"house_abandoned", &"watchtower", &"tower_ruin", &"windmill", &"paving", &"bed_soil", &"castle_keep", &"mine", &"lighthouse", &"lab_ruin", &"great_tree", &"nest_giant", &"barrow", &"cavern", &"ziggurat", &"arcade"]

var data: WorldData
var root: Node3D
var origin := Vector2.ZERO
var rot := 0.0
var lived_in := true
var rng := RandomNumberGenerator.new()
var layout: RefCounted            ## Keeps the layout object alive until its last step has run.
var _steps: Array[Callable] = []


func _init(world: WorldData, parent: Node3D, x: float, z: float, yaw: float, random_seed: int) -> void:
	data = world
	root = parent
	origin = Vector2(x, z)
	rot = yaw
	rng.seed = random_seed


## Local offset in metres to world x/z.
func at(x: float, z: float) -> Vector2:
	return origin + Vector2(x, z).rotated(-rot)


func ground(x: float, z: float) -> Vector3:
	var p := at(x, z)
	return Vector3(p.x, data.height_at(p.x, p.y), p.y)


## Queues one model standing on the ground. yaw 0 faces local +Z. opt: size, sink, tilt (Basis), y (absolute height), up, reach, lived_in.
func put(id: StringName, x: float, z: float, yaw := 0.0, opt := {}) -> void:
	_steps.append(put_now.bind(id, x, z, yaw, opt))


func put_now(id: StringName, x: float, z: float, yaw := 0.0, opt := {}) -> Node3D:
	var p := ground(x, z)
	p.y = opt.get("y", p.y) + opt.get("up", 0.0) - opt.get("sink", 0.0)
	var b: Basis = opt.get("tilt", Basis.IDENTITY) * Basis(Vector3.UP, rot + yaw).scaled(Vector3.ONE * float(opt.get("size", 1.0)))
	var alive: bool = opt.get("lived_in", lived_in)
	var node := ModelSpawner.spawn(root, id, Transform3D(b, p), opt.get("reach", 1400.0 if ModelSpawner.path_of(id).contains("/places/") or id in Sockets.BUILDINGS else 190.0), alive)
	if id in Sockets.BUILDINGS or id in ROOFED:
		var mesh := node.find_children("*", "MeshInstance3D", true, false)
		if not mesh.is_empty():
			Footprints.add(node.transform, (mesh[0] as MeshInstance3D).mesh.get_aabb(), 0.7)
	Sockets.unpack(node, self, alive)
	return node


## Queues many copies of one model. Each entry is [x, z, yaw] or [x, z, yaw, size].
func many(id: StringName, spots: Array, reach := 220.0, sink := 0.0) -> void:
	_steps.append(func() -> void:
		var list: Array[Transform3D] = []
		for s: Array in spots:
			list.append(Transform3D(Basis(Vector3.UP, rot + s[2]).scaled(Vector3.ONE * (s[3] if s.size() > 3 else 1.0)), ground(s[0], s[1]) - Vector3(0, sink, 0)))
		ModelSpawner.spawn_many(root, id, list, reach))


func after(step: Callable) -> void:
	_steps.append(step)


## Furniture and doors go before further buildings, so that nearby houses are never empty for long.
func next(step: Callable) -> void:
	_steps.push_front(step)


func is_done() -> bool:
	return _steps.is_empty()


func work(until_usec: int) -> void:
	while not _steps.is_empty() and Time.get_ticks_usec() < until_usec:
		var s: Callable = _steps.pop_front()
		s.call()
	if _steps.is_empty():
		layout = null
