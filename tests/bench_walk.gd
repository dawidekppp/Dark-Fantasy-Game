extends Node
## godot --headless --fixed-fps 60 res://tests/bench_walk.tscn    Runs along the roads at sprint speed and lists how long the game logic takes per frame (no drawing).

var world: World


func _ready() -> void:
	Session.slot = 96
	Session.world_seed = 1
	world = (load(Session.WORLD) as PackedScene).instantiate()
	add_child(world)
	while not world.ready_to_play:
		await get_tree().process_frame
	var w := world.data
	for route: Array in [["village and road", 0], ["second road", 1], ["third road", 2]]:
		var line := w.roads[route[1]]
		await _run(route[0], line)
	SaveManager.erase(96)
	get_tree().quit()


func _run(label: String, line: PackedVector2Array) -> void:
	var p := world.player
	p.set_physics_process(false)
	p.teleport(Vector3(line[0].x, world.data.height_at(line[0].x, line[0].y) + 0.1, line[0].y))
	world._focus_all()
	await world.wait_until_settled()
	var times := PackedFloat32Array()
	var i := 1
	var at := line[0]
	for frame in 2400:
		while i < line.size() and at.distance_to(line[i]) < 0.2:
			i += 1
		if i >= line.size():
			break
		at = at.move_toward(line[i], 7.2 / 60.0)
		p.global_position = Vector3(at.x, world.data.height_at(at.x, at.y) + 0.05, at.y)
		var a := Time.get_ticks_usec()
		await get_tree().process_frame
		times.append((Time.get_ticks_usec() - a) / 1000.0)
	times.sort()
	print("%-18s %d frames: median %.2f ms, 95 %% %.2f ms, 99 %% %.2f ms, worst %.1f ms, over 8 ms: %d" % [label, times.size(), times[times.size() / 2], times[int(times.size() * 0.95)], times[int(times.size() * 0.99)], times[-1], times.size() - times.bsearch(8.0)])
