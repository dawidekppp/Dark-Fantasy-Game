extends "res://tests/test_ocean.gd"
## godot --headless --fixed-fps 60 res://tests/test_phase5.tscn -- part=together|rounds [kind=coast] [tier=3] [seed=7] [giant=fenstrider] [legend=kraken]
## Land, giants and sea in one expedition. `together` plays the loop: leave, meet everything, save, load, sell at home.
## `rounds` walks a giant round its whole valley at speed and checks what it walks through.


func _travel(legend: String) -> void:
	ExpeditionRun.depart(g, {kind = _args.kind, tier = int(_args.tier), seed = int(_args.seed), hours = 2.0, name = "Test land", provisions = ["guide", "tracker", "wagon"], legend = legend, giant = _args.get("giant", "")})
	await _arrive()


func _giant() -> Giant:
	var l := world.creatures.giants.list
	return l[0] if not l.is_empty() else null


func _together() -> void:
	get_tree().physics_frame.connect(func() -> void:
		if is_instance_valid(p):   # Nobody dies in this test.
			p.health = 100.0)
	var e := world.creatures
	var b := _giant()
	_expect(b != null, "a giant lives here: %s" % (b.def.title if b else "none"))
	_expect(sea != null, "and there is a sea")
	_expect(e.data.pois.any(func(q: Dictionary) -> bool: return q.has("sea")), "with places on its floor")
	_expect(e.data.scenery.size() > 10, "%d things stand beside the paths" % e.data.scenery.size())
	print("      ", world.away.track(), " Wagon %d l, %d secrets marked." % [world.away.hold.max_bulk, int(Session.place.guided)])
	_expect(world.away.track().contains(b.def.title) and int(Session.place.guided) == 3, "the tracker names it, the guide has marked his places")
	for i in b.route.size():
		var s := b.route[i]
		_expect(Giants._free(e.data, s.x, s.z, 24.0), "stop %d of the round is clear of places, scenery and bridges" % i)
	# Live events while a giant is there.
	var h: Happenings = world.away.happenings
	for id: String in ["migration", "wisps", "hart", "tremor", "star"]:
		var before := e.data.pois.size()
		var ok := h.happen(id)
		for q in e.data.pois.slice(before):
			_expect(not e.giants.crosses(Vector2(q.x, q.z), 40.0), "%s puts %s off the giant's way" % [id, q.type])
		print("      ", id, ": ", "happens" if ok else "finds no room")
		await _frames(30)
	# A meeting with the giant, a blow with a good blade, then the sea, then the giant again.
	g.pack.add(ItemStack.make(&"star_blade", 1, 0.5))
	g.pack.add(ItemStack.make(&"ironwood_shield", 1, 0.5))
	_expect(absf(p.combat.strength - 2.8) < 0.01 and absf(p.cover - 0.75) < 0.01, "blade and shield count once (%.2f, %.2f)" % [p.combat.strength, p.cover])
	await _to(b.global_position + Vector3(b.def.radius + 26.0, 1.0, 0))
	p.health = 100.0
	await _frames(120)
	_expect(g.seen_beasts.size() > 0 or e.giants.told.size() > 0, "the giant is noticed: %s" % str(e.giants.told.keys()))
	var hp := b.health
	var foot := b.hit_point(p.global_position)
	e.player_strike(foot + Vector3(b.hit_radius() + 0.8, 0, 0), Vector3.LEFT, PlayerCombat.REACH, 17.0 * p.combat.strength)
	_expect(b.health < hp, "a blow lands on its foot (%.0f less)" % (hp - b.health))
	hp = b.health
	e.player_thrust(foot + Vector3(b.hit_radius() + 1.0, 1.0, 0), Vector3.LEFT, 4.0, 17.0)
	_expect(b.health < hp, "and so does a thrust from a boat (%.0f less)" % (hp - b.health))
	await _into(7.0, 14.0, -4.0)
	p.health = 100.0
	await _frames(400)
	var fish := e.creatures.filter(func(c: Creature) -> bool: return c is SeaCreature).size()
	print("      in the sea: %d sea animals, %d creatures, legend %s" % [fish, e.creatures.size(), Session.place.legend])
	_expect(e.creatures.has(b) and is_instance_valid(b), "the giant still lives while the player dives")
	for c in e.creatures:
		if c is SeaCreature:
			_expect(world.data.height_at(c.global_position.x, c.global_position.z) < 0.0, "%s is in the water" % c.def.title)
		elif not c.def.swims and not c is Giant and c.global_position.y < -3.0:
			_expect(false, "%s walks on the sea floor" % c.def.title)
	# Save in the land, load, go home, sell.
	var camp: Vector3 = world.data.settlement
	await _to(Vector3(camp.x + 4.0, world.data.height_at(camp.x + 4.0, camp.z) + 0.5, camp.z))
	p.health = 100.0
	for id: StringName in [&"pearl", &"crag_plate", &"amber"]:
		g.pack.add(ItemStack.make(id, 2, 0.6))
	var at := b.global_position
	var share := b.health / b.def.health
	world.save_game(false)
	Session.load_slot(SLOT)
	await _arrive()
	b = _giant()
	_expect(b != null and b.global_position.distance_to(at) < 25.0 and absf(b.health / b.def.health - share) < 0.02, "after loading the giant is where it was, with its wounds")
	_expect(g.pack.count(&"pearl") >= 2 and world.away.happenings.done.size() > 0, "pack and events are kept")
	world.away.go_home()
	await _arrive()
	g.ui.close()
	_expect(world.at_home and g.pack.count(&"pearl") + g.shop.delivery.count(&"pearl") + g.shop.storage.count(&"pearl") >= 2, "home again with all three kinds of goods")
	for id: StringName in [&"pearl", &"crag_plate", &"amber"]:
		g.shop.fixtures[0].put([&"pearl", &"crag_plate", &"amber"].find(id), ItemStack.make(id, 2, 0.6))
		g.book.prices[id] = roundi(Items.of(id).value)
	g.book.reputation = 900.0
	var money := g.book.money
	g.shop.customers.rng.seed = 3
	for i in 120:
		g.shop.customers.quick_visit()
	_expect(g.book.money > money, "and customers buy them: %d coins, sold %s" % [g.book.money - money, str(g.book.sold.keys())])


## The whole round of a giant, many times faster than life, with the player nearby but out of sight.
func _rounds() -> void:
	var e := world.creatures
	var b := _giant()
	_expect(b != null, "a giant lives here: %s" % (b.def.title if b else "none"))
	e.player_present = false
	p.set_physics_process(false)
	world.env.hour = 22.0 if b.def.id == &"shepherd" or b.info.sleeps == "day" else 9.0   # Awake, whatever its habits.
	world.env.frozen_time = true
	var brain := b.brain as GiantBrain
	var stops := {}
	var into := 0
	var worst := INF
	var last := b.global_position
	var still := 0
	for i in 60 * 60 * 9:
		await get_tree().physics_frame
		if i % 30 == 0:
			if i % 3600 == 0:
				print("      minute %d: %s of %.0f m to stop %d, mood %d" % [i / 3600, b.global_position.snapped(Vector3.ONE), b.global_position.distance_to(b.route[brain.leg]), brain.leg, brain.mood])
			p.global_position = b.global_position + Vector3(30, 20, 0)
			stops[brain.leg] = true
			brain._rest_for = 0.0
			for s in e.data.scenery:
				var d := Vector2(s.x - b.global_position.x, s.z - b.global_position.z).length()
				worst = minf(worst, d)
				if d < 6.0:
					into += 1
			still = still + 1 if b.global_position.distance_to(last) < 0.2 else 0
			last = b.global_position
			if stops.size() >= b.route.size():
				break
			if still > 200:
				print("      stands still at %s, mood %d" % [b.global_position, brain.mood])
				break
	_expect(stops.size() >= b.route.size(), "it reaches %d of %d stops" % [stops.size(), b.route.size()])
	_expect(into == 0, "never inside fallen trunks or stones (nearest %.0f m)" % worst)
