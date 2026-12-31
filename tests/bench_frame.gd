extends "res://tests/test_explore.gd"
## godot --headless --fixed-fps 60 res://tests/bench_frame.tscn    What the game logic costs per frame, without drawing.


func _ready() -> void:
	Session.slot = 86
	Session.world_seed = 7
	await _wake()
	var g := world.gameplay
	g.book.reputation = 200.0
	for e: Array in [["sawmill", 17.0, 2.0], ["cottage_a", -17.0, 3.0], ["shed", 0.0, -30.0]]:
		var s := g.property._add(e[0], g.property._next, Vector2(e[1], e[2]), 0.0, 1.0)
		g.property._next += 1
		g.property._take_up(s)
	g.shop.set_open(true)
	for i in 5:
		g.shop.customers.send()
	await _measure("home, five customers", HomeYard.spawn_point(world.data), 600)
	await _start({kind = "dark", tier = 3, seed = 7, hours = 1.0, name = "dark"})
	world.creatures.active = true
	var h := _heart()
	await _measure("deepest dark wood", Vector3(h.x, world.data.height_at(h.x, h.z) + 0.5, h.z + 25.0), 300)
	for k: String in (["jungle", "peaks", "plains"] if Regions.all().has("jungle") else ["ancient"]):
		var t := Time.get_ticks_msec()
		await _start({kind = k, tier = 2, seed = 7, hours = 1.0, name = k})
		print("%s loaded in %.1f s" % [k, (Time.get_ticks_msec() - t) / 1000.0])
		world.creatures.active = true
		h = _heart()
		await _measure(k, Vector3(h.x, world.data.height_at(h.x, h.z) + 0.5, h.z + 25.0), 300)
	SaveManager.erase(Session.slot)
	get_tree().quit()


func _measure(what: String, at: Vector3, warm: int) -> void:
	world.player.teleport(at, 0.0)
	world._focus_all()
	await world.wait_until_settled()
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


func _heart() -> Dictionary:
	return world.data.pois.filter(func(p: Dictionary) -> bool: return p.id == "heart")[0]
