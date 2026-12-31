extends Node
## godot --headless --fixed-fps 60 res://tests/test_places.tscn    Walks through every door on the property, up the stairs, into the caves and over the bridges of the expedition lands.
## part=home|lands

const SLOT := 97
var _fails := 0
var world: World


func _expect(ok: bool, what: String) -> void:
	print("%s  %s" % ["ok  " if ok else "FAIL", what])
	if not ok:
		_fails += 1


func _ready() -> void:
	SaveManager.erase(SLOT)
	Session.slot = SLOT
	Session.world_seed = 7
	var only := OS.get_cmdline_user_args()
	if not only.has("part=lands"):
		await _open({})
		await _homes()
	if not only.has("part=home"):
		var seen := {}
		for kind: String in ["temperate", "coast", "swamp", "mountain", "dark"]:
			await _open({kind = kind, tier = 2, seed = 7, hours = 6.0, name = kind})
			print("    ", kind)
			await _places(seen)
			await _bridge()
		_expect(seen.size() >= 8 and seen.keys().any(func(t: String) -> bool: return t.begins_with("cave")), "%d kinds of places, caves among them" % seen.size())
	SaveManager.erase(SLOT)
	print("RESULT %d failures" % _fails)
	get_tree().quit(_fails)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _go(p: Vector3) -> void:
	world.player.set_physics_process(false)
	world.player.teleport(p + Vector3(0, 0.08, 0))
	world._focus_all()
	await world.wait_until_settled()
	world.player.set_physics_process(true)
	await _frames(8)


## Walks straight towards a point and reports how close the player got.
func _walk(to: Vector3, seconds: float) -> float:
	var p := world.player
	var best := INF
	Input.action_press("move_forward")
	for i in int(seconds * 60.0):
		var d := Vector2(to.x - p.global_position.x, to.z - p.global_position.z)
		best = minf(best, d.length())
		if best < 0.35:
			break
		world.rig.yaw = atan2(-d.x, -d.y)
		await get_tree().physics_frame
	Input.action_release("move_forward")
	await _frames(6)
	return best


## Names what the player is pushing against.
func _blockers() -> void:
	Input.action_press("move_forward")
	await _frames(3)
	var p := world.player
	for i in p.get_slide_collision_count():
		var c := p.get_slide_collision(i)
		var n := c.get_collider() as Node
		var node := n as Node3D
		print("      blocked by %s at %s in its own space, feet at %s" % [n.get_parent().name, node.to_local(c.get_position()).snappedf(0.01), node.to_local(p.global_position).snappedf(0.01)])
	Input.action_release("move_forward")


## Presses the interact key and counts the doors that are open around the player.
func _press_interact() -> int:
	for pressed: bool in [true, false]:
		var key := InputEventAction.new()
		key.action = "interact"
		key.pressed = pressed
		Input.parse_input_event(key)
		await _frames(2)
	return get_tree().get_nodes_in_group("doors").filter(func(d: Door) -> bool: return d.is_open and d._middle().distance_to(world.player.global_position) < 3.2).size()


func _open(place: Dictionary) -> void:
	if world:
		world.queue_free()
		await _frames(3)
	Session.place = place
	world = (load(Session.WORLD) as PackedScene).instantiate()
	add_child(world)
	while not world.ready_to_play:
		await get_tree().process_frame
	world.env.frozen_time = true
	world.player.god_mode = true


## Raises every kind of house on the property and goes in through its door. Workshops with open sides have no door.
func _homes() -> void:
	var prop := world.gameplay.property
	prop.land = 2
	for k: String in Property.catalogue():
		var model: String = Property.catalogue()[k].get("model", "")
		if not SettlementBuilder.ENTRANCES.has(model) or Property.catalogue()[k].has("shop"):
			continue
		var s: Structure = null
		for i in 400:
			var at := Vector2.from_angle(i * 2.4) * (16.0 + i * 0.09) + Property.CENTRE
			if prop.blocked(k, at, 0.0) == "":
				s = prop._add(k, prop._next, at, 0.0, 1.0)
				prop._next += 1
				prop._clear_ground(s)
				break
		_expect(s != null, "%s fits on the land" % k)
		if s == null:
			continue
		prop.changed.emit()
		await _frames(3)
		if not s.find_children("*", "Door", true, false).is_empty():
			await _enter(s, model)
		else:
			print("      %s stands open" % k)
		match k:
			"tavern": await _climb(s, Vector2(4.9, -3.75), Vector2(4.9, 1.4), 2.8)
			"townhouse": await _climb(s, Vector2(2.2, -2.45), Vector2(2.2, 2.1), 2.5)
			"mill": await _climb(s, Vector2(0.0, 5.2), Vector2(0.0, 1.0), 0.9)
		prop.all.erase(s)
		s.queue_free()
		await _frames(3)


func _enter(s: Structure, model: String) -> void:
	var e: Array = SettlementBuilder.ENTRANCES[model]
	var door := s.global_transform * Vector3(e[0], 0, e[1])
	door.y = world.data.height_at(door.x, door.z)
	var inside := s.global_transform * Vector3(e[2], 0.3, e[3])
	await _go(door)
	# Faces the house and presses the interact key, like a player would.
	var look := inside - door
	world.rig.yaw = atan2(-look.x, -look.z)
	await _frames(4)
	var opened := await _press_interact()
	if opened == 0:   # The door is at the top of steps.
		await _walk(inside, 1.5)
		opened = await _press_interact()
	await _frames(55)
	var left := await _walk(inside, 5.0)
	var room := Rooms.at(world.player.global_position + Vector3(0, 1, 0))
	_expect(left < 0.9 and not room.is_empty() and opened > 0, "%s: walked in through %d door(s), %.1f m from the middle" % [s.def.title, opened, left])
	if left >= 0.9:
		await _blockers()
	var camera_in := not Rooms.at(world.rig.camera.global_position).is_empty()
	await _frames(30)
	_expect(world.rig.indoors and (camera_in or world.rig.distance < 3.0), "%s: camera moves in close" % s.def.title)


## Walks from one point of a building to another, in the model's own coordinates.
func _climb(s: Structure, from: Vector2, to: Vector2, rise: float) -> void:
	await _go(s.global_transform * Vector3(from.x, 0.0 if s.kind == "mill" else 0.36, from.y))
	var y := world.player.global_position.y
	await _walk(s.global_transform * Vector3(to.x, 0, to.y), 5.0)
	var up := world.player.global_position.y - y
	if up <= rise:
		await _blockers()
	_expect(up > rise, "%s: climbed %.1f m of stairs" % [s.def.title, up])


func _places(seen: Dictionary) -> void:
	for q in world.data.pois:
		if seen.has(q.type) or q.type in ["settlement", "arrival", "lode"]:
			continue
		seen[q.type] = true
		var dir := Vector3(sin(q.rot), 0, cos(q.rot))
		var at := Vector3(q.x, 0, q.z) + dir * 22.0
		at.y = maxf(world.data.height_at(at.x, at.z), -1.2)
		await _go(at)
		var root: Node3D = world.places._live.get(q.id)
		var meshes := root.find_children("*", "MeshInstance3D", true, false).size() + root.find_children("*", "MultiMeshInstance3D", true, false).size() if root else 0
		_expect(meshes >= 5, "%s: %d models at %s" % [q.type, meshes, q.name])
		if q.type.begins_with("cave"):
			await _walk(Vector3(q.x, 0, q.z) + dir * 9.0, 6.0)
			await _walk(Vector3(q.x, 0, q.z) + dir * 3.0, 5.0)
			var r := Rooms.at(world.player.global_position + Vector3(0, 1, 0))
			_expect(r.get("kind", &"") == &"cave", "%s: walked inside" % q.type)


func _bridge() -> void:
	var done := 0
	for i in world.data.bridges.size():
		if done >= 2:
			break
		var b: Dictionary = world.data.bridges[i]
		var dir := Vector3(sin(b.rot), 0, cos(b.rot))
		var m := Vector3(b.x, 0, b.z)
		var a: Vector3 = m - dir * (b.length * 0.5 + 5.0)
		var c: Vector3 = m + dir * (b.length * 0.5 + 5.0)
		a.y = world.data.height_at(a.x, a.z)
		await _go(a)
		var wet := false
		var p := world.player
		Input.action_press("move_forward")
		for k in 900:
			var d := Vector2(c.x - p.global_position.x, c.z - p.global_position.z)
			if d.length() < 1.5:   # The goal lies 5 m past the bridge, where a stump may stand beside the bend of the road.
				break
			wet = wet or p.mode == Player.Mode.SWIM or p.global_position.y < b.level + 0.2
			world.rig.yaw = atan2(-d.x, -d.y)
			if k % 40 == 0 and OS.get_cmdline_user_args().has("debug"):
				var q := p.global_position - m
				print("        along %.1f side %.1f, feet %.2f over the water, ground %.2f, mode %d" % [q.dot(dir), q.dot(Vector3(dir.z, 0, -dir.x)), p.global_position.y - b.level, world.data.height_at(p.global_position.x, p.global_position.z) - b.level, p.mode])
			await get_tree().physics_frame
		Input.action_release("move_forward")
		if Vector2(c.x - p.global_position.x, c.z - p.global_position.z).length() > 2.0:
			await _blockers()
		var left := Vector2(c.x - p.global_position.x, c.z - p.global_position.z).length()
		_expect(left < 3.5 and not wet, "bridge %d (%.0f m): crossed on foot with dry feet (%.1f m left%s)" % [i, b.length, left, ", fell in" if wet else ""])
		done += 1
