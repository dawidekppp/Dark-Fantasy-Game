extends "res://tests/test_explore.gd"
## godot --headless --fixed-fps 60 res://tests/bench_frame.tscn    What the game logic costs per frame, without drawing.


func _ready() -> void:
	Session.slot = 86
	Session.world_seed = 7
	await _enter()
	world.creatures.active = true
	await _measure("village by day, everybody at work", SettlementBuilder.spawn_point(world.data), 900)
	for t: String in ["great_tree", "castle", "hamlet", "crystals"]:
		var p := _poi(t)
		await _measure(PlaceInfo.title(t), Vector3(p.x, world.data.height_at(p.x, p.z) + 0.5, p.z + 25.0), 240)
	SaveManager.erase(Session.slot)
	get_tree().quit()


func _measure(what: String, at: Vector3, warm: int) -> void:
	await _go(at)
	await _frames(warm)
	var a := 0.0
	var worst := 0.0
	var t := Time.get_ticks_usec()
	for i in 300:
		await get_tree().process_frame
		var n := Time.get_ticks_usec()
		a += n - t
		worst = maxf(worst, n - t)
		t = n
	print("%-36s %.2f ms a frame, worst %.1f ms, %d creatures, %d nodes" % [what, a / 300000.0, worst / 1000.0, world.creatures.creatures.size(), int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))])
