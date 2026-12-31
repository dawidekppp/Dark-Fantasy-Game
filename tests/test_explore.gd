extends "res://tests/test_places.gd"
## godot --headless --fixed-fps 60 res://tests/test_explore.tscn -- part=boat|trade|contracts|places
## Boats, traders and landmarks in the expedition lands, contracts at home, the map's knowledge, and saving all of it.

var g: Gameplay


func _ready() -> void:
	var part := "boat"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("part="):
			part = a.trim_prefix("part=")
	Session.slot = {boat = 81, trade = 82, contracts = 83, places = 84}[part]
	SaveManager.erase(Session.slot)
	Session.world_seed = 7
	await _start({})
	await call("_" + ("landmarks" if part == "places" else part))
	SaveManager.erase(Session.slot)
	print("RESULT %d failures" % _fails)
	get_tree().quit(_fails)


func _start(place: Dictionary) -> void:
	if world:
		world.queue_free()
		await _frames(3)
	Session.place = place
	await _wake()


func _wake() -> void:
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
	await _wake()


func _poi(type: String) -> Dictionary:
	var found := world.data.pois.filter(func(p: Dictionary) -> bool: return p.type == type)
	return found[0] if not found.is_empty() else {}


## Travels until a land holds this kind of place.
func _land_with(type: String) -> Dictionary:
	if not world.at_home and not _poi(type).is_empty():
		return _poi(type)
	for luck: Array in [[7, 2], [12, 1], [12, 3], [21, 2], [33, 3]]:   # Seed and distance; hamlets are rare.
		for kind: String in Regions.all():
			if JSON.stringify(Regions.all()[kind]).contains('"%s"' % type):
				await _start({kind = kind, tier = luck[1], seed = luck[0], hours = 6.0, name = kind})
				if not _poi(type).is_empty():
					print("    %s in %s" % [type, kind])
					return _poi(type)
	_expect(false, "some land holds a %s" % type)
	return {}


func _key(action: String, seconds: float) -> void:
	Input.action_press(action)
	await _frames(int(seconds * 60.0))
	Input.action_release(action)


func _boat() -> void:
	await _land_with("landing")
	_expect(g.boats.ids().size() >= 1, "boats lie ready in %d places" % g.boats.ids().size())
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
	_expect(g.tally.get("rowed", 0) == 1, "journal counts the boat trip")


func _trade() -> void:
	for type: String in ["hamlet", "merchant_camp"]:
		var p := await _land_with(type)
		if p.is_empty():
			continue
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


## Contracts of all three kinds, handed over and paid at the board.
func _contracts() -> void:
	var base := {from = "Test", coins = 100, rep = 10.0, until = 9, have = 0, done = false}
	var supply := base.merged({id = 900, kind = "supply", item = "wolf_pelt", n = 2, tier = 0})
	var fetch := base.merged({id = 902, kind = "fetch", item = "iron_ore", n = 3, tier = 0})
	var hunt := base.merged({id = 901, kind = "hunt", species = "wolf", n = 2})
	g.contracts.taken.clear()
	g.contracts.offers.assign([supply, hunt, fetch])
	for c: Dictionary in [supply, hunt, fetch]:
		_expect(g.contracts.take(c), "took: %s. %s" % [g.contracts.describe(c), g.contracts.hint(c)])
	var pelts := g.pack.count(&"wolf_pelt")
	_expect(not g.contracts.deliver(supply), "nothing to deliver yet")
	g.pack.add(ItemStack.make(&"wolf_pelt", 2, 0.5))
	var money := g.book.money
	_expect(g.contracts.deliver(supply) and g.book.money == money + 100 and g.pack.count(&"wolf_pelt") == pelts, "supply contract paid")
	g.shop.storage.add(ItemStack.make(&"iron_ore", 3, 0.5))
	_expect(g.contracts.deliver(fetch) and g.book.money == money + 200, "rare goods are taken from the storeroom and paid")
	for i in 2:
		var herd := world.creatures.spawn_group(Species.of(&"wolf"), world.player.global_position + Vector3(8, 0, 4), 1)
		await _frames(2)
		herd.members[0].take_hit(9999.0, world.player)
	_expect(hunt.done, "hunt counts the wolves")
	await _again()
	hunt = g.contracts.taken.filter(func(c: Dictionary) -> bool: return c.kind == "hunt")[0]
	_expect(hunt.done and g.beasts.get("wolf", 0) == 2, "contracts and hunting record survive a save")
	money = g.book.money
	_expect(g.contracts.claim(hunt) and g.book.money == money + 100, "the hunt is paid at the board")
	_expect(g.contracts.finished == 3, "three contracts finished")
	g.contracts.taken.append(base.merged({id = 903, kind = "hunt", species = "boar", n = 1, until = 2}, true))
	g.contracts.morning(5)
	_expect(g.contracts.taken.is_empty() and g.contracts.offers.size() >= 3, "late contracts lapse, new ones appear (%d)" % g.contracts.offers.size())
	for c in g.contracts.offers:
		_expect(g.contracts.describe(c) != "" and int(c.coins) > 0, "%s, %d coins" % [g.contracts.describe(c), int(c.coins)])


func _landmarks() -> void:
	var p := await _land_with("lighthouse")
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
	await _stair(await _land_with("castle"), "castle_keep", Vector3(5.1, -4.6, 0.4), [Vector3(5.1, 5.0, 3.0), Vector3(-5.0, 5.1, 5.6), Vector3(-5.1, -4.4, 7.6)], 6.6)
	_expect(g.chart.viewed.has(_poi("castle").id), "the wall walk of the castle gives a wide view")
	for type: String in ["castle", "mine", "lab_ruin", "great_tree", "nest", "crystals", "lost_village", "aqueduct", "landing"]:
		p = await _land_with(type)
		if p.is_empty():
			continue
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
