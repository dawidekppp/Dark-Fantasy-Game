extends "res://tests/test_places.gd"
## godot --headless --fixed-fps 60 res://tests/test_explore.tscn -- part=boat|trade|village|places
## Boats, traders, contracts, village projects, goals, the map's knowledge, and saving all of it.

var g: Gameplay


func _ready() -> void:
	var part := "boat"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("part="):
			part = a.trim_prefix("part=")
	Session.slot = {boat = 81, trade = 82, village = 83, places = 84}[part]
	SaveManager.erase(Session.slot)
	Session.world_seed = 7
	await _enter()
	await call("_" + part)
	SaveManager.erase(Session.slot)
	print("RESULT %d failures" % _fails)
	get_tree().quit(_fails)


func _enter() -> void:
	world = (load(Session.WORLD) as PackedScene).instantiate()
	add_child(world)
	while not world.ready_to_play:
		await get_tree().process_frame
	g = world.gameplay
	world.env.hour = 10.0
	world.env.set_weather(&"clear", true)
	world.creatures.active = false


## Saves, throws the world away and loads it again.
func _again() -> void:
	world.save_game(false)
	world.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	_expect(Session.load_data(Session.slot), "save can be read")
	await _enter()


func _poi(type: String) -> Dictionary:
	return world.data.pois.filter(func(p: Dictionary) -> bool: return p.type == type)[0]


func _key(action: String, seconds: float) -> void:
	Input.action_press(action)
	await _frames(int(seconds * 60.0))
	Input.action_release(action)


func _boat() -> void:
	_expect(g.boats.ids().size() >= 4, "boats lie ready in %d places" % g.boats.ids().size())
	for id: String in g.boats.ids():
		var at: Vector3 = g.boats._spots[id].origin
		_expect(at.y - world.data.height_at(at.x, at.z) > Boat.DRAUGHT, "%s floats (%.1f m of water)" % [id, at.y - world.data.height_at(at.x, at.z)])
	var id: String = g.boats.ids()[0]
	var spot: Transform3D = g.boats._spots[id]
	var dock := spot.origin - spot.basis.x * 2.0 - spot.basis.z * 1.0
	await _go(dock + Vector3(0, 0.9, 0))
	await _frames(60)
	_expect(world.player.global_position.y > spot.origin.y, "the jetty carries the player (%.2f m above the water)" % (world.player.global_position.y - spot.origin.y))
	var b := g.boats.fetch(id)
	world.player.turn_to(spot.basis.get_euler().y + PI * 0.5)
	world.rig.yaw = atan2(-(b.global_position.x - world.player.global_position.x), -(b.global_position.z - world.player.global_position.z))
	world.rig.pitch = -0.5
	world.rig.snap()
	await _frames(20)
	_expect(g.interactor.target == b.grip, "the prompt offers the boat: %s" % g.interactor._main)
	b.cargo.add(ItemStack.make(&"log", 3, 0.5))
	g.interactor._use()
	await _frames(5)
	_expect(world.player.seat == b and b.rowed, "player sits in the boat")
	var from := b.global_position
	await _key("move_forward", 6.0)
	var far := from.distance_to(b.global_position)
	_expect(far > 12.0, "rowed %.1f m in 6 s" % far)
	_expect(world.player.global_position.distance_to(b.global_position) < 1.0 and world.player.mode == Player.Mode.GROUND, "player moves with the boat and stays dry")
	var yaw := b.rotation.y
	await _key("move_left", 1.5)
	_expect(absf(angle_difference(yaw, b.rotation.y)) > 0.4, "steers")
	await _key("move_forward", 45.0)   # Straight on until the far shore stops it.
	var depth := b.global_position.y - world.data.height_at(b.global_position.x, b.global_position.z)
	_expect(depth > 0.2, "never runs up on land (%.2f m deep)" % depth)
	g.interactor._use()
	await _frames(40)
	_expect(world.player.seat == null and not b.rowed, "player leaves the boat")
	await _go(dock)
	var rest := b.global_position
	await _again()
	b = g.boats.fetch(id)
	_expect(b.global_position.distance_to(rest) < 0.5 and b.cargo.count(&"log") == 3, "boat and its cargo are where they were left")
	_expect(g.goals.value("boat") == 1, "journal counts the boat trip")


func _trade() -> void:
	for type: String in ["hamlet", "merchant_camp"]:
		var p := _poi(type)
		var o := g.outposts.all[p.id]
		await _go(Vector3(p.x, world.data.height_at(p.x, p.z), p.z) + Vector3(4, 0.5, 4))
		await _frames(200)
		_expect(g.outposts._people.has(p.id) and g.outposts._people[p.id].size() >= 3, "%s: people live there" % p.name)
		var v: Villager = g.outposts._people[p.id][0]
		_expect(v.interact_alt_prompt(world.player) == "Trade", "%s trades" % v.person_name)
		var wanted: String = o.def().wants[0]
		var s := ItemStack.make(StringName(wanted), 6, 0.45)
		var asked := o.offer(s)
		_expect(asked > Items.of(StringName(wanted)).value * 1.1, "pays well for %s: %d" % [wanted, o.offer(s)])
		_expect(o.offer(ItemStack.make(&"branch", 1, 0.45)) <= 2, "pays little for branches")
		await _go(v.global_position + Vector3(1.4, 0.2, 0))
		v.interact_alt(world.player)
		await _frames(3)
		var panel := g.ui.panel as TradePanel
		_expect(panel != null, "trade window opens")
		g.pack.add(s)
		var money := g.book.money
		var purse := o.purse
		panel.refresh()
		var slot := ItemSlot.new(g.pack.stacks.filter(func(q: ItemStack) -> bool: return String(q.id) == wanted)[0])
		panel._sell(slot, MOUSE_BUTTON_LEFT, true)
		_expect(g.book.money > money and purse - o.purse == g.book.money - money, "sold 5 for %d coins" % (g.book.money - money))
		var first := o.offer(ItemStack.make(StringName(wanted), 1, 0.45))
		_expect(first < asked, "wants less after buying")
		var id: StringName = o.stock.keys()[0]
		var had := g.pack.count(id)
		money = g.book.money
		panel._buy(ItemSlot.new(ItemStack.make(id, 1, 0.5)), MOUSE_BUTTON_LEFT, false)
		_expect(g.pack.count(id) == had + 1 and money - g.book.money == o.price_to_buy(id), "bought %s for %d" % [id, money - g.book.money])
		g.ui.close()
		slot.free()
		var heard := g.chart.heard.size()
		v.interact(world.player)
		_expect(g.chart.heard.size() == heard + 1, "a talk puts a new place on the map")
	# Contracts of all three kinds.
	var home := Vector2(world.data.settlement.x, world.data.settlement.z)
	var o: Outpost = g.outposts.all[_poi("merchant_camp").id]
	var base := {from = "Test", coins = 100, rep = 10.0, until = 9, have = 0, done = false}
	var supply := base.merged({id = 900, kind = "supply", place = o.id, item = "wolf_pelt", n = 2, tier = 0})
	var hunt := base.merged({id = 901, kind = "hunt", species = "wolf", n = 2})
	var place := g.chart.unknown_near(home, 1)[0]
	var survey := base.merged({id = 902, kind = "survey", place = place.id})
	g.contracts.taken.clear()
	g.contracts.offers.assign([supply, hunt, survey])
	for c: Dictionary in [supply, hunt, survey]:
		_expect(g.contracts.take(c), "took: %s. %s" % [g.contracts.describe(c), g.contracts.hint(c)])
	_expect(g.chart.knows(place.id), "a survey marks its place on the map")
	var near := world.player.global_position
	_expect(not g.contracts.deliver(supply, near), "nothing to deliver yet")
	var pelts := g.pack.count(&"wolf_pelt")
	g.pack.add(ItemStack.make(&"wolf_pelt", 2, 0.5))
	var money := g.book.money
	_expect(g.contracts.deliver(supply, near) and g.book.money == money + 100 and g.pack.count(&"wolf_pelt") == pelts, "supply contract paid")
	for i in 2:
		var herd := world.creatures.spawn_group(Species.of(&"wolf"), near + Vector3(8, 0, 4), 1)
		await _frames(2)
		herd.members[0].take_hit(9999.0, world.player)
	_expect(hunt.done, "hunt counts the wolves")
	await _again()
	hunt = g.contracts.taken.filter(func(c: Dictionary) -> bool: return c.kind == "hunt")[0]
	_expect(hunt.done and g.beasts.get("wolf", 0) == 2, "contracts and hunting record survive a save")
	place = g.chart.place(place.id)
	await _go(Vector3(place.x, world.data.height_at(place.x, place.z) + 0.5, place.z))
	await _frames(60)
	survey = g.contracts.taken.filter(func(c: Dictionary) -> bool: return c.kind == "survey")[0]
	_expect(survey.done, "survey done on arrival")
	money = g.book.money
	_expect(g.contracts.claim(hunt) and g.contracts.claim(survey) and g.book.money == money + 200, "both paid at the board")
	_expect(g.contracts.finished == 3, "three contracts finished")
	g.contracts.taken.append(base.merged({id = 903, kind = "hunt", species = "boar", n = 1, until = 2}, true))
	g.contracts.morning(5)
	_expect(g.contracts.taken.is_empty() and g.contracts.offers.size() >= 3, "late contracts lapse, new ones appear (%d)" % g.contracts.offers.size())
	for c in g.contracts.offers:
		_expect(g.contracts.describe(c) != "" and int(c.coins) > 0, "%s, %d coins" % [g.contracts.describe(c), int(c.coins)])


func _village() -> void:
	g.book.money = 9000
	g.book.reputation = 900.0
	var calm := g.shop.customers.interval()
	var salt := g.shop.supply_price(&"salt") + g.shop.supply_price(&"knife")
	for id: String in Projects.ALL:
		_expect(g.projects.missing(id) == "Materials missing", "%s needs materials" % id)
		for k: String in Projects.ALL[id].goods:
			g.shop.storage.max_bulk = 9999.0
			g.shop.storage.max_stacks = 400
			g.shop.storage.add(ItemStack.make(StringName(k), Projects.ALL[id].goods[k], 0.5))
		_expect(g.projects.start(id), "%s ordered" % id)
	for day in range(2, 6):
		world.env.day = day
		await _frames(3)
	_expect(g.projects.done.size() == Projects.ALL.size() and g.projects.get_child_count() > Projects.ALL.size(), "all projects stand in the village")
	_expect(g.shop.customers.interval() < calm and g.shop.customers.closing_hour() == 22.0, "more customers, later closing")
	_expect(g.shop.supply_price(&"salt") + g.shop.supply_price(&"knife") < salt, "supplies are cheaper")
	_expect(world.creatures.guarded > 0.0, "road watch keeps predators away")
	world.player.health = 20.0
	g.projects._heal()
	_expect(world.player.health == 100.0, "healer heals")
	await _go(SettlementBuilder.spawn_point(world.data))
	for i in 60:
		await _frames(30)
		if world.townsfolk.residents.any(func(r: Resident) -> bool: return r.body != null and r.arrived):
			break
	await _frames(60)
	var stuck := world.townsfolk.residents.filter(func(r: Resident) -> bool: return r.body != null).size()
	_expect(stuck > 10, "%d people walk the village with the new buildings" % stuck)
	# Panels open on every page without errors.
	g.chart.rumour(Vector2(world.data.settlement.x, world.data.settlement.z))
	for page: String in ["Contracts", "Orders", "Village"]:
		g.ui.open_board(page)
		await _frames(2)
	for page: String in ["Goals", "Contracts", "Places", "Creatures"]:
		g.ui.open_chronicle(page)
		await _frames(2)
	g.ui.close()
	world.toggle_map()
	await _frames(2)
	var canvas: WorldMap.MapCanvas = world.world_map._canvas
	var at := canvas._to_screen(Vector2(world.data.settlement.x, world.data.settlement.z))
	canvas._point(at)
	_expect(world.world_map._info.text.begins_with("Hollowmere"), "map tells about a place")
	canvas._choose(at)
	_expect(g.chart.goal_name() == "Hollowmere", "click tracks a place")
	g.chart.add_pin(world.data.settlement.x + 300.0, world.data.settlement.z)
	g.chart.track_point(g.chart.pins[0].x, g.chart.pins[0].z)
	world.toggle_map()
	await _frames(60)
	_expect(world.hud.goal.begins_with("Your mark"), "compass leads to the mark: %s" % world.hud.goal)
	_expect(world.hud.task != "", "next goal is shown: %s" % world.hud.task)
	# Frame keeper decides sensibly.
	var k := Settings.keeper
	for i in 6:
		k.judge(30.0, 16.6)
	_expect(k.factor < 0.7, "picture gets coarser when the card is too slow (%.2f)" % k.factor)
	for i in 90:
		k.judge(5.0, 16.6)
	_expect(k.factor == 1.0, "and sharp again when there is room")
	Settings.rebind("journal", KEY_L)
	_expect(Settings.key_of("journal") == KEY_L and InputMap.action_get_events("journal").size() == 1, "keys can be changed")
	Settings.rebind("map", KEY_L)
	_expect(Settings.key_of("map") == KEY_L and Settings.key_of("journal") == KEY_M, "a taken key is swapped")
	Settings.reset_keys()
	for p: Control in [SettingsPanel.new(), SavesPanel.new(true)]:
		add_child(p)
		if p is SettingsPanel:
			for page: String in ["Sound", "Controls", "Game", "Graphics"]:
				p.page = page
				p._fill()
		await _frames(2)
		p.queue_free()
	await _again()
	_expect(g.projects.done.size() == Projects.ALL.size() and world.creatures.guarded > 0.0 and g.chart.pins.size() == 1 and g.chart.heard.size() > 0, "projects, marks and rumours survive a save")


## The new places can be entered and climbed.
func _places() -> void:
	var p := _poi("lighthouse")
	await _go(Vector3(p.x, world.data.height_at(p.x, p.z) + 0.5, p.z + 14.0))
	await _frames(30)
	var known := g.chart.heard.size()
	var top := Vector3.INF
	var space := world.get_world_3d().direct_space_state
	for i in 32:   # Highest floor around the lamp.
		var d := Vector2.from_angle(i * TAU / 32.0) * 3.4
		var from := Vector3(p.x + d.x, world.data.height_at(p.x, p.z) + 15.5, p.z + d.y)
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from - Vector3(0, 6, 0), 1))
		if hit and hit.normal.y > 0.8:
			top = hit.position
	_expect(top != Vector3.INF, "the gallery has a floor")
	await _go(top)
	await _frames(90)
	_expect(world.player.global_position.y > world.data.height_at(p.x, p.z) + 9.0, "the gallery carries the player")
	_expect(g.chart.viewed.has(p.id) and g.chart.heard.size() > known, "the view from the lighthouse marks %d places" % (g.chart.heard.size() - known))
	# On foot up the outer stair of the lighthouse and the stair inside the castle's keep (points in Blender coordinates).
	var spiral := []
	for k in range(0, 63, 3):
		var a := -PI * 0.5 + TAU * 1.22 * k / 62.0
		spiral.append(Vector3(cos(a) * 3.82, sin(a) * 3.82, 13.0 * k / 62.0))
	await _stair(p, "lighthouse", Vector3(-1.5, -3.9, 0.3), spiral, 12.0)
	await _stair(_poi("castle"), "castle_keep", Vector3(5.1, -4.6, 0.4), [Vector3(5.1, 5.0, 3.0), Vector3(-5.0, 5.1, 5.6), Vector3(-5.1, -4.4, 7.6)], 6.6)
	_expect(g.chart.viewed.has(_poi("castle").id), "the wall walk of the castle gives a wide view")
	for type: String in ["castle", "mine", "lab_ruin", "great_tree", "nest", "crystals", "lost_village", "aqueduct", "landing"]:
		p = _poi(type)
		var c := Vector2(p.x, p.z)
		var start := c + Vector2(0, 26.0).rotated(-p.rot)
		await _go(Vector3(start.x, world.data.height_at(start.x, start.y) + 0.3, start.y))
		var best := await _walk(Vector3(p.x, 0, p.z), 12.0)
		_expect(world.places.found.has(p.id), "%s found on foot, came within %.1f m" % [p.name, best])


func _stair(p: Dictionary, model: String, foot: Vector3, way: Array, rise: float) -> void:
	await _go(Vector3(p.x, world.data.height_at(p.x, p.z) + 0.5, p.z + 20.0))
	await _frames(20)
	var t: Transform3D = (world.places._live[p.id].find_child(model + "*", true, false) as Node3D).global_transform
	var at := func(b: Vector3) -> Vector3: return t * Vector3(b.x, b.z, -b.y)
	await _go(at.call(foot))
	await _frames(20)
	var y := world.player.global_position.y
	for b: Vector3 in way:
		await _walk(at.call(b), 4.0)
	var got := world.player.global_position.y - y
	if got < rise:
		await _blockers()
	_expect(got >= rise, "%s: walked %.1f m up the stair" % [model, got])
	await _frames(60)
