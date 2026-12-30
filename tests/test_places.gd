extends Node
## godot --headless --fixed-fps 60 res://tests/test_places.tscn    Walks through every door of the village, up the stairs, into the caves and over bridges.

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
	world = (load(Session.WORLD) as PackedScene).instantiate()
	add_child(world)
	while not world.ready_to_play:
		await get_tree().process_frame
	world.env.frozen_time = true
	var only := OS.get_cmdline_user_args()
	if not only.has("rest"):
		await _village()
	if only.has("village"):
		get_tree().quit(_fails)
		return
	await _climb(&"tavern", Vector2(4.9, -3.75), Vector2(4.9, 1.4), 2.8)
	await _climb(&"townhouse_a", Vector2(2.2, -2.45), Vector2(2.2, 2.1), 2.5)
	await _climb(&"granary", Vector2(0.0, 5.2), Vector2(0.0, 1.0), 0.9)
	await _places()
	await _bridge()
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


## The smithy, sawmill, greenhouse and tannery are open: no doors and no dark room.
func _village() -> void:
	var p := world.player
	for place in SettlementBuilder.places(world.data):
		if place.kind in ["gate", "well", "market", "shop"] or place.id.begins_with("shed"):   # Sheds are open lean-tos without a door.
			continue
		await _go(place.door)
		# Faces the house and presses the interact key, like a player would.
		var look: Vector3 = place.inside - place.door
		world.rig.yaw = atan2(-look.x, -look.z)
		await _frames(4)
		var opened := await _press_interact()
		if opened == 0 and place.kind != "smithy":   # The granary door is at the top of its steps.
			await _walk(place.inside, 1.5)
			opened = await _press_interact()
		await _frames(55)
		var left := await _walk(place.inside, 5.0)
		var room := Rooms.at(p.global_position + Vector3(0, 1, 0))
		_expect(left < 0.9 and (not room.is_empty() or place.kind in ["smithy", "works"]) and (opened > 0 or place.kind in ["smithy", "works"]), "%s: walked in through %d door(s), %.1f m from the middle" % [place.name, opened, left])
		if left >= 0.9:
			await _blockers()
		var camera_in := not Rooms.at(world.rig.camera.global_position).is_empty()
		await _frames(30)
		_expect(place.kind in ["smithy", "works"] or world.rig.indoors and (camera_in or world.rig.distance < 3.0), "%s: camera moves in close" % place.name)


## Finds a building and walks from one point of it to another, in the model's own coordinates.
func _climb(id: StringName, from: Vector2, to: Vector2, rise: float) -> void:
	for h: Array in SettlementBuilder.HOUSES:
		if h[0] != id:
			continue
		var w := world.data
		var spot := func(q: Vector2) -> Vector3:
			var v := (Vector2(h[3], h[4]) + q.rotated(-h[5])).rotated(-w.settlement_rot)
			return Vector3(w.settlement.x + v.x, w.settlement.y, w.settlement.z + v.y)
		var a: Vector3 = spot.call(from)
		await _go(a + Vector3(0, 0.36 if id != &"granary" else 0.0, 0))
		var y := world.player.global_position.y
		await _walk(spot.call(to), 5.0)
		if world.player.global_position.y - y <= rise:
			await _blockers()
		_expect(world.player.global_position.y - y > rise, "%s: climbed %.1f m of stairs" % [id, world.player.global_position.y - y])
		return


func _places() -> void:
	var seen := {}
	for q in world.data.pois:
		if seen.has(q.type) or q.type == "settlement":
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
		if done >= 4:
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
			if d.length() < 1.5:
				break
			wet = wet or p.mode == Player.Mode.SWIM or p.global_position.y < b.level + 0.2
			world.rig.yaw = atan2(-d.x, -d.y)
			await get_tree().physics_frame
		Input.action_release("move_forward")
		if Vector2(c.x - p.global_position.x, c.z - p.global_position.z).length() > 2.0:
			await _blockers()
		var left := Vector2(c.x - p.global_position.x, c.z - p.global_position.z).length()
		_expect(left < 2.0 and not wet, "bridge %d (%.0f m): crossed on foot with dry feet (%.1f m left%s)" % [i, b.length, left, ", fell in" if wet else ""])
		done += 1
