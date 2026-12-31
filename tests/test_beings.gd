extends Node
## godot --headless --fixed-fps 60 res://tests/test_beings.tscn    Creatures, combat and townsfolk in the real game scene.

var SLOT := 90
var _fails := 0
var world: World


func _expect(ok: bool, what: String) -> void:
	print("%s  %s" % ["ok  " if ok else "FAIL", what])
	if not ok:
		_fails += 1


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _open(place := {}) -> void:
	if world:
		world.queue_free()
		await _frames(3)
	Session.place = place
	world = (load(Session.WORLD) as PackedScene).instantiate()
	add_child(world)
	while not world.ready_to_play:
		await get_tree().process_frame


func _go(x: float, z: float) -> void:
	var d := world.data
	var h := d.height_at(x, z)
	world.player.set_physics_process(false)
	world.player.teleport(Vector3(x, maxf(h, d.water_level_at(x, z, h) - 1.3) + 0.1, z))
	world._focus_all()
	await world.wait_until_settled()
	world.player.set_physics_process(true)
	await _frames(10)


## A dry, fairly flat place in a biome, away from the settlement.
func _find(biome: int) -> Vector3:
	var d := world.data
	for i in 9000:
		var x := fmod(i * 611.3, 6400.0) - 3200.0
		var z := fmod(i * 977.7, 6400.0) - 3200.0
		var h := d.height_at(x, z)
		if d.biome_at(x, z, h) == biome and h > 2.0 and d.normal_at(x, z, 12.0).y > 0.96 and d.rim_at(x, z) < -300.0 and d.river_at(x, z).x > 60.0 and Vector2(x - d.settlement.x, z - d.settlement.z).length() > 250.0:
			return Vector3(x, h, z)
	return Vector3.ZERO


## Everything runs by default; `-- part=town` runs one part, so parts can run side by side.
func _part(id: String) -> bool:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("part="):
			return a == "part=" + id
	return true


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("part="):
			SLOT = 90 + ["town", "wild", "fight", "save"].find(a.trim_prefix("part="))
	SaveManager.erase(SLOT)
	Session.slot = SLOT
	Session.world_seed = 7
	if _part("town"):
		await _open()
		await _town()
	if _part("wild"):
		await _wild()
	if _part("fight"):
		await _fight()
	if _part("save"):
		await _open()
		await _save()
	SaveManager.erase(SLOT)
	print("RESULT %d failures" % _fails)
	get_tree().quit(_fails)


## The property: hired people live in its houses and follow their day, travellers pass on the road.
func _town() -> void:
	var g := world.gameplay
	var t := world.townsfolk
	world.env.frozen_time = true
	world.env.hour = 10.0
	g.property.land = 2
	for k: String in ["cottage_a", "cottage_b", "stone_house", "townhouse", "tavern"]:
		for i in 400:
			var at := Vector2.from_angle(i * 2.4) * (16.0 + i * 0.1) + Property.CENTRE
			if g.property.blocked(k, at, 0.0) == "":
				g.property._clear_ground(g.property._add(k, g.property._next, at, 0.0, 1.0))
				g.property._next += 1
				break
	_expect(g.property.beds() >= 12, "%d beds in the houses" % g.property.beds())
	g.book.reputation = 5000.0
	g.book.money = 5000
	for i in 8:
		var w := g.production.meet(["farmer", "carpenter", "smith", "porter"][i % 4])
		g.production.hire(w, ["cashier", "carrier", "gatherer", "builder"][i % 4])
	_expect(g.production.staff().size() == 8, "8 people are hired")
	g.property.changed.emit()
	for i in 1800:
		await get_tree().physics_frame
		if t.nav.baked and t.residents.filter(func(r: Resident) -> bool: return r.body != null).size() >= 8:
			break
	_expect(t.nav.baked and t.nav._mesh.get_polygon_count() > 50, "walk mesh baked (%d polygons)" % t.nav._mesh.get_polygon_count())
	var hired := t.residents.filter(func(r: Resident) -> bool: return r.worker.hired())
	var bodies := hired.filter(func(r: Resident) -> bool: return r.body != null)
	_expect(bodies.size() >= 6, "%d hired people live here" % bodies.size())
	var looks := {}
	for r: Resident in bodies:
		var l := r.body.look
		looks["%s %s %s %s %s %s" % [l.head, l.hair, l.beard, l.hat, l.outfit, l.cloth_a]] = true
	_expect(looks.size() >= bodies.size() - 1, "%d different looks" % looks.size())
	await _frames(300)
	_expect(hired.filter(func(r: Resident) -> bool: return r.plan == "work").size() >= 5, "people work in the morning: %s" % [hired.map(func(r: Resident) -> String: return r.plan)])
	t.send("pass")
	_expect(not t.travellers.is_empty(), "a traveller comes along the road")
	var from := {}
	for r in t.residents:
		if r.body:
			from[r.id] = r.body.global_position
	world.env.hour = 22.5
	await _frames(60 * 100)
	var moved := 0
	var home := 0
	for r in hired:
		if r.body and from.has(r.id) and from[r.id].distance_to(r.body.global_position) > 2.0:
			moved += 1
		if r.plan == "sleep" and r.arrived:
			home += 1
	_expect(moved >= 5 and home >= 6, "evening: %d walked away from work, %d are home" % [moved, home])
	var with_body := t.residents.filter(func(r: Resident) -> bool: return r.body != null)
	var sunk := with_body.filter(func(r: Resident) -> bool: return r.body.global_position.y < world.data.height_at(r.body.global_position.x, r.body.global_position.z) - 0.3).size()
	var lost := hired.filter(func(r: Resident) -> bool: return r.body and r.body.global_position.distance_to(world.data.settlement) > 90.0).size()
	_expect(lost == 0, "nobody left the property (%d)" % lost)
	_expect(sunk == 0, "nobody sank into the ground (%d)" % sunk)
	world.env.hour = 10.0
	await _frames(60)
	var who: Resident = hired.filter(func(r: Resident) -> bool: return r.body and r.body.visible)[0]
	who.body.interact(world.player)
	_expect(world.hud._toast.text.begins_with(who.body.person_name) or g.ui.panel != null, "talking works: %s" % world.hud._toast.text)


## The wildlife lives in the expedition lands; the home land has none.
func _land(kind: String) -> Dictionary:
	return {kind = kind, tier = 1, seed = 7, hours = 6.0, name = kind}


func _wild() -> void:
	var seen := {}
	var most := 0
	for kind: String in ["temperate", "coast", "swamp", "mountain", "dark"]:
		await _open(_land(kind))
		print("    ", kind)
		most = maxi(most, await _roam(seen))
	_expect(seen.size() >= 9, "%d species met across the lands" % seen.size())
	_expect(most <= Ecosystem.LIMIT + 8, "at most %d creatures loaded" % most)


func _roam(seen: Dictionary) -> int:
	var eco := world.creatures
	var most := 0
	world.player.god_mode = true
	for b: int in [0, 1, 2, 3, 4, 5, 6, 7, 8]:
		var at := _find(b)
		if at == Vector3.ZERO:
			continue
		for night: bool in [false, true]:
			world.env.hour = 1.0 if night else 11.0
			eco.clear()
			await _go(at.x, at.z)
			await _frames(200)
			var here := {}
			for h: Herd in eco._herds.values():
				here[h.def.id] = here.get(h.def.id, 0) + h.alive()
			seen.merge(here)
			most = maxi(most, eco.creatures.size())
			print("      biome %d %s: %s" % [b, "night" if night else "day", here])
	return most


func _clean(at: Vector3) -> void:
	var eco := world.creatures
	eco.clear()
	eco._timer = 1e9
	await _go(at.x, at.z)
	eco.clear()
	eco._timer = 1e9
	await _frames(3)


func _fight() -> void:
	await _open(_land("temperate"))
	var eco := world.creatures
	var p := world.player
	world.env.hour = 12.0
	var at := _find(0)
	await _clean(at)
	var unknown := []
	for def: SpeciesDef in Species.all().values():
		for id: StringName in def.drops:
			if Items.of(id) == null:
				unknown.append(id)
	_expect(unknown.is_empty(), "every creature drop is a real item %s" % str(unknown))
	# Deer run.
	var deer := eco.spawn_group(Species.of(&"deer"), at + Vector3(9, 0, 0), 4)
	await _frames(240)
	var d := deer.centre().distance_to(p.global_position)
	_expect(d > 24.0, "deer flee from a nearby player (%.0f m away after 4 s)" % d)
	# Wolves hunt rabbits or deer.
	await _clean(at)
	eco.player_present = false
	var pack := eco.spawn_group(Species.of(&"wolf"), at + Vector3(20, 0, 0), 3)
	var prey := eco.spawn_group(Species.of(&"deer"), at + Vector3(38, 0, 0), 2)
	for w in pack.members:
		w.brain.hunger = 1.0
	var kills := 0
	for i in 60 * 90:
		await get_tree().physics_frame
		kills = prey.members.filter(func(c: Creature) -> bool: return is_instance_valid(c) and c.dead).size()
		if i % 240 == 0 and "debug" in OS.get_cmdline_user_args():
			var w: Creature = pack.members[0]
			var q: Creature = prey.members[0]
			print("      hunt %d s: wolf state %d, speed %.1f of %.1f, %.0f m from deer running %.1f of %.1f" % [i / 60, w.brain.state, w.speed, w.natural_speed("run"), w.global_position.distance_to(q.global_position), q.speed, q.natural_speed("run")])
		if kills > 0:
			break
	_expect(kills > 0, "a wolf pack hunts down a deer without the player")
	eco.player_present = true
	# Every fighter reaches and hurts a player who stands still.
	for id: StringName in [&"boar", &"wolf", &"bear", &"hoarback", &"hollow", &"ashback", &"crab", &"fenmaw", &"rat", &"spider"]:
		await _clean(at)
		p.god_mode = false
		p.revive(100.0)
		var def := Species.of(id)
		world.env.hour = 1.0 if def.hours == SpeciesDef.Hours.NIGHT or id == &"wolf" else 12.0
		var g := eco.spawn_group(def, at + Vector3(0.8 if id == &"crab" else def.alarm * 0.45 + 1.5, 0, 0), 3 if id == &"wolf" else 1)
		if id == &"crab":   # Groups spawn scattered by up to a metre, more than a crab's reach.
			g.members[0].global_position = p.global_position + Vector3(0.8, 0.1, 0)
		var t := 0
		while t < 60 * 30 and p.health > 99.0:
			await get_tree().physics_frame
			t += 1
			p.velocity = Vector3.ZERO
			if id == &"crab" and t % 200 == 1 and "debug" in OS.get_cmdline_user_args():
				var k := g.members[0]
				print("      crab state %d, %.2f m, felt %.2f, gait %s, once %s cd %.1f" % [k.brain.state, k.global_position.distance_to(p.global_position), k.brain._player_felt(), k.gait, k._once, k._cooldown])
		_expect(p.health < 99.0, "%s attacks (first hit after %.1f s, health %.0f, state %s)" % [def.title, t / 60.0, p.health, g.members[0].brain.state])
		p.god_mode = true
	# The player kills a boar with the sword and takes its yield.
	await _clean(at)
	world.env.hour = 12.0
	p.revive(100.0)
	var boar: Creature = eco.spawn_group(Species.of(&"boar"), at + Vector3(3, 0, 0), 1).members[0]
	var swings := 0
	for i in 60 * 40:
		if boar.dead:
			break
		var to := boar.global_position - p.global_position
		world.rig.yaw = atan2(-to.x, -to.z)
		if to.length() > 3.6:   # It ran for its life: bring it back, this is about the sword.
			boar.global_position = p.global_position + Vector3(3, 0.1, 0)
		p.stamina = 100.0
		if not p.combat.is_busy() and Vector2(to.x, to.z).length() < 2.6:
			p.combat.attack()
			swings += 1
		await get_tree().physics_frame
	_expect(boar.dead, "a boar dies after %d sword strokes" % swings)
	await _frames(100)
	_expect(boar.interact_prompt(p) != "", "carcass offers: %s" % boar.interact_prompt(p))
	var before: int = world.gameplay._drops.size()
	boar.interact(p)
	await _frames(5)
	_expect(world.gameplay._drops.size() > before, "butchering leaves %d goods on the ground" % (world.gameplay._drops.size() - before))
	# Dodging through a blow.
	p.god_mode = false
	p.revive(100.0)
	await _frames(20)
	p.combat.dodge()
	await _frames(3)
	_expect(not p.take_hit(30.0, p.global_position + Vector3(1, 0, 0), "x") and p.health > 99.0, "a dodge avoids the blow")
	await _frames(60)
	await _open()   # Falling in the wild ends the trip (test_expedition part=fall); this is about dying at home.
	p = world.player
	p.take_hit(500.0, p.global_position + Vector3(1, 0, 0), "Killed by a test")
	await _frames(400)
	while world._dying:
		await get_tree().process_frame
	_expect(p.health > 50.0 and p.global_position.distance_to(world.data.settlement) < 40.0, "death brings the player home (%.0f health)" % p.health)


func _save() -> void:
	var eco := world.creatures
	eco._timer = 0.0
	eco._losses["1,2,0"] = [2, world.env.day]
	world.save_game(false)
	world.queue_free()
	await _frames(5)
	Session.load_data(SLOT)
	await _open()
	_expect(world.creatures._losses.has("1,2,0") and int(world.creatures._losses["1,2,0"][0]) == 2, "killed animals stay dead after loading")
