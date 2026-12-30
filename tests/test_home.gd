extends Node
## godot --headless --fixed-fps 60 res://tests/test_home.tscn -- part=land|build|people|save    The permanent property.

const SLOT := 95
var world: World
var g: Gameplay
var _fails := 0


func _ready() -> void:
	Session.slot = SLOT
	Session.world_seed = 7
	var part := "land"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("part="):
			part = a.trim_prefix("part=")
		elif a.begins_with("seed="):
			Session.world_seed = int(a.trim_prefix("seed="))
	await _open()
	await call("_" + part)
	SaveManager.erase(SLOT)
	print("RESULT %d failures" % _fails)
	get_tree().quit(_fails)


func _expect(ok: bool, what: String) -> void:
	print("  ok   " if ok else "  FAIL ", what)
	if not ok:
		_fails += 1


func _open() -> void:
	if world:
		world.queue_free()
		await world.tree_exited
	world = (load(Session.WORLD) as PackedScene).instantiate()
	add_child(world)
	while not world.ready_to_play:
		await get_tree().process_frame
	g = world.gameplay


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _land() -> void:
	var d := world.data
	_expect(world.at_home, "the game starts at home")
	var low := INF
	var high := -INF
	for i in 24:
		for r: float in [10.0, 30.0, 45.0, 58.0]:
			var h := d.height_at(cos(i * TAU / 24.0) * r, sin(i * TAU / 24.0) * r)
			low = minf(low, h)
			high = maxf(high, h)
	_expect(high - low < 1.5, "the yard is level (%.2f m)" % (high - low))
	var ring := INF
	for i in 72:
		var a := i * TAU / 72.0
		var top := -INF
		for r in range(280, 900, 20):
			top = maxf(top, d.height_at(cos(a) * r, sin(a) * r))
		ring = minf(ring, top)
	print("       lowest point of the ring: %.0f m above the yard" % (ring - HomeGenerator.LEVEL))
	_expect(d.lakes.size() == 1 and d.water_level_at(d.lakes[0].cx, d.lakes[0].cz, d.height_at(d.lakes[0].cx, d.lakes[0].cz)) > 0.0, "the pond holds water")
	_expect(d.bridges.size() >= 1, "a bridge carries the road over the brook")
	_expect(world.player.global_position.distance_to(g.shop.global_position) < 25.0, "the player stands near the shop")
	await _frames(60)
	_expect(world.player.is_on_floor(), "on firm ground")
