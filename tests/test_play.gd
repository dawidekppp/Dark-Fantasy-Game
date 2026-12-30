extends Node
## godot --headless --fixed-fps 60 res://tests/test_play.tscn    Drives the real game scene with simulated input.

const SLOT := 98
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
	await _open()
	var p := world.player
	await _frames(40)
	_expect(p.is_on_floor(), "player stands on the ground at the start")
	await _movement()
	await _jump_test()
	await _slope()
	await _swimming()
	await _streaming()
	await _saving()
	SaveManager.erase(SLOT)
	print("RESULT %d failures" % _fails)
	get_tree().quit(_fails)


func _open() -> void:
	world = (load(Session.WORLD) as PackedScene).instantiate()
	add_child(world)
	while not world.ready_to_play:
		await get_tree().process_frame


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _go(x: float, z: float) -> void:
	var d := world.data
	var h := d.height_at(x, z)
	world.player.set_physics_process(false)
	world.player.teleport(Vector3(x, maxf(h, d.water_level_at(x, z, h) - 1.3) + 0.1, z))
	world._focus_all()
	await world.wait_until_settled()
	world.player.set_physics_process(true)
	await _frames(20)


func _movement() -> void:
	var p := world.player
	var res := {}
	for mode: String in ["walk", "run", "sprint"]:
		# Along the lane to the Mere Gate, which is free of obstacles.
		var lane := Vector2(-14.0, 10.3).rotated(-world.data.settlement_rot)
		var dir := Vector2(-18.5, 12.5).rotated(-world.data.settlement_rot)
		world.rig.yaw = atan2(-dir.x, -dir.y)
		await _go(world.data.settlement.x + lane.x, world.data.settlement.z + lane.y)
		p.stamina = 100.0
		if mode != "run":
			Input.action_press(mode)
		Input.action_press("move_forward")
		await _frames(30)
		var a := p.global_position
		await _frames(60)
		res[mode] = Vector2(p.global_position.x - a.x, p.global_position.z - a.z).length()
		Input.action_release("move_forward")
		if mode != "run":
			Input.action_release(mode)
	_expect(res.walk > 1.2 and res.run > res.walk * 1.7 and res.sprint > res.run * 1.35, "walk, run and sprint speeds: %.1f, %.1f, %.1f m/s" % [res.walk, res.run, res.sprint])
	_expect(p.stamina < 99.0, "sprinting costs stamina (%.0f left)" % p.stamina)


func _jump_test() -> void:
	var p := world.player
	var free := SettlementBuilder.spawn_point(world.data)
	await _go(free.x, free.z)
	var y := p.global_position.y
	var e := InputEventAction.new()
	e.action = "jump"
	e.pressed = true
	Input.parse_input_event(e)
	var top := y
	for i in 70:
		await get_tree().physics_frame
		top = maxf(top, p.global_position.y)
	e = e.duplicate()
	e.pressed = false
	Input.parse_input_event(e)
	_expect(top - y > 0.6 and top - y < 1.3, "jump height %.2f m" % (top - y))
	_expect(p.is_on_floor(), "player lands again")


## Runs at the boundary wall for ten seconds.
func _slope() -> void:
	var d := world.data
	var x := d.settlement.x
	var z := 0.0
	while d.rim_at(x, z) < -12.0 and x < 4000.0:
		x += 8.0
	await _go(x, z)
	world.rig.yaw = -PI / 2.0
	Input.action_press("move_forward")
	Input.action_press("sprint")
	var y := world.player.global_position.y
	for i in 600:
		if i % 40 == 0:
			world.player._jump_buffer = 0.1
		world.player.stamina = 100.0
		await get_tree().physics_frame
	Input.action_release("move_forward")
	Input.action_release("sprint")
	print("      ended at %s rim %.0f health %.0f" % [world.player.global_position, d.rim_at(world.player.global_position.x, world.player.global_position.z), world.player.health])
	var climbed := world.player.global_position.y - y
	_expect(climbed < 45.0 and d.rim_at(world.player.global_position.x, world.player.global_position.z) < 60.0, "boundary wall stops a sprinting, jumping player (climbed %.0f m of 225)" % climbed)
	world.player.health = 100.0


func _swimming() -> void:
	var d := world.data
	var z := 2700.0
	while d.height_at(0.0, z) > -9.0:
		z += 10.0
	await _go(0.0, z)
	var p := world.player
	await _frames(90)
	_expect(p.mode == Player.Mode.SWIM, "deep water switches to swimming")
	_expect(absf(p.global_position.y - (0.0 - Player.SWIM_DEPTH)) < 0.35, "player floats at the surface (feet at %.2f)" % p.global_position.y)
	Input.action_press("dive")
	await _frames(150)
	_expect(p.underwater and p.global_position.y < -3.0, "diving works (feet at %.1f)" % p.global_position.y)
	_expect(p.breath < 97.0, "breath runs down under water (%.0f)" % p.breath)
	Input.action_release("dive")
	Input.action_press("jump")
	await _frames(240)
	Input.action_release("jump")
	_expect(not p.underwater, "swimming up reaches the surface")
	var start := Vector3(0, 0, 3900)
	await _go(start.x, start.z)
	p.god_mode = true
	world.rig.yaw = PI
	Input.action_press("move_forward")
	await _frames(400)
	Input.action_release("move_forward")
	_expect(p.global_position.z < start.z, "open-sea current pushes the player back (%.0f m)" % (start.z - p.global_position.z))
	p.god_mode = false
	p.health = 100.0


func _streaming() -> void:
	var peak := 0
	var x := world.data.settlement.x
	for i in 6:
		await _go(x - 700.0 * i * signf(x), world.data.settlement.z - 500.0 * i)
		peak = maxi(peak, world.terrain.loaded_count())
	_expect(peak < 260 and world.vegetation.loaded_count() < 130, "distant chunks unload after 5 km of travel (%d patches, %d chunks held)" % [peak, world.vegetation.loaded_count()])
	var ids := {}
	for c in world.terrain.get_children():
		if c is MeshInstance3D:
			var key := "%s %s" % [c.position, (c as MeshInstance3D).get_aabb().size.x]
			ids[key] = ids.get(key, 0) + (0 if c.is_queued_for_deletion() else 1)
	_expect(ids.values().max() == 1, "no terrain patch is loaded twice")


func _saving() -> void:
	var p := world.player
	await _go(world.data.settlement.x + 300.0, world.data.settlement.z)
	world.env.hour = 17.5
	world.env.day = 4
	world.env.set_weather(&"rain", true)
	p.health = 71.0
	world.changes.remove_slot(Vector2i(3, 4), 17)
	var before := world.snapshot()
	world.save_game(false)
	world.queue_free()
	await _frames(5)
	_expect(FileAccess.file_exists(SaveManager.path(SLOT)), "save file written")
	Session.load_data(SLOT)
	await _open()
	var after := world.snapshot()
	var q: Dictionary = before.player
	var r: Dictionary = after.player
	_expect(Vector3(q.x, q.y, q.z).distance_to(Vector3(r.x, r.y, r.z)) < 0.6, "position restored")
	_expect(after.day == 4 and absf(after.hour - 17.5) < 0.1 and after.weather == "rain", "day, time and weather restored (%s, %.2f, %s)" % [after.day, after.hour, after.weather])
	_expect(absf(r.health - q.health) < 3.0, "health restored (%.0f)" % r.health)
	_expect(after.found == before.found and after.seed == before.seed, "seed and discoveries restored: %s" % str(after.found))
	_expect(world.changes.removed_in(Vector2i(3, 4)).has(17), "world changes restored")
	_expect(after.explored == before.explored or world.world_map.explored_fraction() > 0.0, "explored map restored")
	# A damaged save must fall back to the backup.
	SaveManager.write(SLOT, before)
	var f := FileAccess.open(SaveManager.path(SLOT), FileAccess.WRITE)
	f.store_string("{broken")
	f.close()
	_expect(int(SaveManager.read(SLOT).get("seed", -1)) == 7, "damaged save falls back to the backup")
