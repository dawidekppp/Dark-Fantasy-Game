extends Node
## godot --headless --fixed-fps 60 res://tests/test_ocean.tscn -- part=dive|sites|life|megalodon|kraken|save|odds|goods [kind=coast] [tier=2] [seed=7]
## Travels to a sea land the way the game does and tries what can be done in the water.

const SLOT := 95
var world: World
var g: Gameplay
var p: Player
var sea: Ocean
var _fails := 0
var _args := {part = "dive", kind = "coast", tier = "2", seed = "7", legend = ""}


func _ready() -> void:
	if get_parent() != get_tree().root or get_tree().current_scene == self:
		var me := (get_script() as GDScript).new() as Node
		get_tree().root.add_child.call_deferred(me)
		return
	for a in OS.get_cmdline_user_args():
		_args[a.get_slice("=", 0)] = a.get_slice("=", 1)
	if _args.part in ["odds", "goods"]:
		call("_" + _args.part)
	else:
		await get_tree().process_frame
		if _args.part == "old":   # A save in slot 93 from an expedition of version 0.7.0.
			Session.load_slot(93)
			await _arrive()
			await _old()
			print("RESULT %d failures" % _fails)
			get_tree().quit(_fails)
			return
		Session.start_new(SLOT, 5)
		await _arrive()
		await _travel(_args.part if _args.part in ["megalodon", "kraken"] else String(_args.legend))
		await call("_" + _args.part)
		SaveManager.erase(SLOT)
	print("RESULT %d failures" % _fails)
	get_tree().quit(_fails)


func _expect(ok: bool, what: String) -> void:
	print("  ok   " if ok else "  FAIL ", what)
	if not ok:
		_fails += 1


func _arrive() -> void:
	var before := world
	while true:
		await get_tree().process_frame
		var w := get_tree().current_scene as World
		if w and w != before and w.ready_to_play:
			world = w
			g = w.gameplay
			p = w.player
			sea = w.ocean
			return


func _travel(legend: String) -> void:
	ExpeditionRun.depart(g, {kind = _args.kind, tier = int(_args.tier), seed = int(_args.seed), hours = 2.0, name = "Test water", legend = legend})
	await _arrive()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


## Puts the player into the water over a floor of a certain depth.
func _into(depth_from: float, depth_to: float, y := -1.32) -> Vector3:
	var s := SeaFloor.spots(world.data, "test%d" % int(depth_from), 1, depth_from, depth_to, 10.0, 0.6)
	_expect(not s.is_empty(), "there is water %d to %d m deep" % [depth_from, depth_to])
	await _to(Vector3(s[0].x, y, s[0].z))
	return s[0]


func _to(at: Vector3) -> void:
	p.teleport(at)
	world.rig.snap()
	world._focus_all()
	await world.wait_until_settled()
	await _frames(20)


func _press(action: String, on: bool) -> void:
	if on:
		Input.action_press(action)
	else:
		Input.action_release(action)


func _dive() -> void:
	var floor_at := await _into(14.0, 24.0)
	_expect(p.mode == Player.Mode.SWIM and not p.underwater, "the player floats at the surface (y %.2f)" % p.global_position.y)
	_press("dive", true)
	await _frames(240)
	_press("dive", false)
	_expect(p.underwater and p.global_position.y < -7.0, "diving works (y %.1f)" % p.global_position.y)
	_expect(world.below.under and world.env.water_over > 3.0, "the view knows it is under water")
	var b := p.breath
	await _frames(300)
	var used := b - p.breath
	_expect(used > 5.0 and p.breath > 40.0, "breath runs out, but slowly (%.0f in 5 s)" % used)
	g.pack.add(ItemStack.make(&"divers_hood", 1, 0.8))
	g.pack.add(ItemStack.make(&"tide_lamp", 1, 0.8))
	g.pack.add(ItemStack.make(&"swim_fins", 1, 0.8))
	await _frames(100)
	b = p.breath
	await _frames(300)
	_expect(absf((b - p.breath) - used * 0.5) < 1.5, "the hood halves it")
	p.set_lantern(true)
	await _frames(60)
	_expect(p._lantern.light_energy > 1.0 and p.fins > 1.2, "lamp and fins work from the pack")
	_expect(g.tonics.drink(ItemStack.make(&"gill_draught", 1, 0.8)), "the gill draught can be drunk")
	await _frames(100)
	b = p.breath
	await _frames(120)
	_expect(p.breath >= b, "and stops the loss of breath")
	_press("jump", true)
	await _frames(600)
	_press("jump", false)
	_expect(not p.underwater and p.breath > 99.0, "back up for air")
	g.tonics.active.clear()
	p.teleport(floor_at + Vector3(0, 1, 0))
	p.breath = 0.0
	var h := p.health
	await _frames(120)
	_expect(p.health < h - 10.0, "staying down too long hurts")
	# A fish on the blade.
	p.health = 100.0
	p.breath = 100.0
	world.rig.pitch = 0.0
	var s := sea.shoals.add("redfin", p.global_position + Vector3(0, 1.1, 0) + p.aim_direction() * 1.6)
	s.vel = Vector3.ZERO
	var n := g.pack.count(&"redfin")
	for i in 60:
		if g.pack.count(&"redfin") > n:
			break
		s.mid = p.global_position + Vector3(0, 1.1, 0) + p.look_direction() * 1.6
		sea.shoals._on_thrust(p.global_position + Vector3(0, 1.1, 0), p.look_direction(), 2.4, [] as Array[Creature])
	_expect(g.pack.count(&"redfin") > n, "fish can be speared")
	p.combat.attack()
	_expect(p.combat.is_busy(), "the blade works under water")


func _sites() -> void:
	var types := {}
	for q in world.data.pois:
		if q.has("sea"):
			types[q.type] = types.get(q.type, 0) + 1
			var deep := SeaFloor.depth_at(world.data, q.x, q.z)
			if deep < SeaPlaces.KINDS[q.type][1][0] - 1.0:
				_expect(false, "%s lies too shallow (%.0f m)" % [q.type, deep])
	print("  places in the sea: ", types)
	_expect(types.size() >= 5, "%d kinds of places on the sea floor" % types.size())
	p.god_mode = true
	for type: String in types:
		var q: Dictionary = world.data.pois.filter(func(e: Dictionary) -> bool: return e.type == type)[0]
		await _to(Vector3(q.x + 6.0, world.data.height_at(q.x, q.z) + 9.0, q.z))
		await _frames(60)
		_expect(world.places._live.has(q.id) and world.places._live[q.id].get_child_count() > 0, "%s is built" % type)
		var loot: Node3D = g.loot._live.get(q.id)
		var n := loot.find_children("*", "StaticBody3D", true, false).size() if loot else 0
		_expect(n > 0, "%s holds something (%d)" % [type, n])
		_expect(world.places.found.has(q.id), "%s is discovered" % type)
		if type == "sea_grotto":
			var y := world.data.height_at(q.x, q.z)
			await _to(Vector3(q.x, y + 1.5, q.z))
			_expect(p.water_level < -4.0, "the grotto holds air (its water stands at %.1f)" % p.water_level)
			var r := Vector2(0.0, -5.6).rotated(-q.rot)
			await _to(Vector3(q.x + r.x, y + 6.0, q.z + r.y))
			await _frames(60)
			_expect(p.is_on_floor() and not p.underwater, "one can stand on the ledge (%.1f above the floor of the cave)" % (p.global_position.y - y))
			var b := p.breath
			await _frames(30)
			_expect(p.breath >= b, "and breathe there")
	_expect(sea.garden._live.size() > 8, "things grow on the sea floor")
	var bodies := 0
	for k: Vector2i in sea.garden._live:
		bodies += sea.garden._live[k].get_child_count()
	print("  garden: %d patches, %d groups" % [sea.garden._live.size(), bodies])


func _life() -> void:
	p.god_mode = true
	var at := await _into(24.0, 40.0, -9.0)
	for i in 40:
		sea.shoals._timer = 0.0
		await _frames(2)
	_expect(sea.shoals.schools.size() >= 3, "%d schools of fish" % sea.shoals.schools.size())
	var c := {}
	for id: StringName in [&"seal", &"shark", &"ray", &"eel", &"whale"]:
		var def := Species.of(id)
		for d: StringName in def.drops:
			_expect(Items.of(d) != null, "%s drops something real: %s" % [id, d])
		c[id] = sea.life.spawn(def, at + Vector3(12.0 + c.size() * 5.0, 10.0, 6.0 if id != &"whale" else 60.0), 1).members[0]
	p.teleport(Vector3(at.x, -9.0, at.z))
	c.shark.global_position = Vector3(at.x + 9.0, -9.0, at.z)
	c.shark.brain.hunger = 0.0
	var seen := {}
	for i in 1500:
		await get_tree().physics_frame
		p.velocity = Vector3.ZERO
		p.global_position = Vector3(at.x, maxf(at.y + 2.0, -9.0), at.z)
		p.breath = 100.0
		for id: StringName in c:
			var b: SeaCreature = c[id]
			if is_instance_valid(b) and not b.dead:
				var f := world.data.height_at(b.global_position.x, b.global_position.z)
				if b.global_position.y < f - 1.0 or b.global_position.y > 0.6:
					seen["bad " + id] = true
				seen["%s %s" % [id, CreatureBrain.State.keys()[b.brain.state]]] = true
	print("  states: ", seen.keys())
	_expect(not seen.keys().any(func(k: String) -> bool: return k.begins_with("bad")), "all of them stay between the floor and the surface")
	_expect(seen.has("shark CIRCLE") and seen.has("shark HUNT"), "the shark circles before it attacks")
	var k: SeaCreature = c.shark
	p.global_position = k.global_position + k.forward3() * 1.0 - Vector3(0, 1.1, 0)
	var n := g.pack.count(&"shark_meat")
	while not k.dead:
		k.take_hit(30.0, p)
	await _frames(30)
	_expect(k.is_in_group("interactable") and k.interact_prompt(p) != "", "a dead shark can be cut up: %s" % k.interact_prompt(p))
	k.interact(p)
	_expect(g.pack.count(&"shark_meat") > n, "and gives meat")
	_expect(g.beasts.get("shark", 0) > 0, "the journal counts it")


func _boat_at(at: Vector3) -> Boat:
	var b := g.boats.fetch("boat_shore")
	b.global_position = Vector3(at.x, 0, at.z)
	b._use()
	return b


func _megalodon() -> void:
	_expect(sea.legend == "megalodon" and sea.lair != Vector3.INF, "it lives in this sea")
	var at := sea.lair
	sea.fate = "later"
	await _to(Vector3(at.x, -1.32, at.z))
	sea.fate = ""
	_expect(g.boats.ids().has("boat_shore"), "a boat lies on the shore")
	var b := _boat_at(at)
	sea._interest = Ocean.NOTICE
	await _frames(5)
	_expect(p.seat == b, "the player sits in the boat")
	var moods := {}
	var low := 100.0
	var t := 0
	while t < 60 * 230 and is_instance_valid(b) and not b.sunk:
		await get_tree().physics_frame
		t += 1
		if is_instance_valid(sea.beast):
			var m := sea.beast as Megalodon
			var key: String = Megalodon.Mood.keys()[m.mood]
			if not moods.has(key):
				moods[key] = snappedf(t / 60.0, 0.1)
			low = minf(low, m.nearest_point(b.global_position).distance_to(b.global_position))
	print("  moods and when: ", moods, "  closest %.1f m" % low)
	_expect(moods.has("PASS") and moods.has("STALK") and moods.has("BUMP") and moods.has("CHARGE"), "it passes, stalks, bumps and charges")
	_expect(moods.get("CHARGE", 0.0) - moods.get("STALK", 0.0) > 20.0, "there is plenty of warning before the first charge")
	_expect(is_instance_valid(b) and b.sunk or b == null, "a boat that never moves is lost in the end")
	await _frames(60)
	_expect(p.seat == null and p.health > 0.0, "the rower ends up in the water, alive (%.0f)" % p.health)
	# To the shallows: it does not follow.
	p.health = 100.0
	var near := await _into(2.0, 5.0)
	var m: Megalodon = sea.beast if is_instance_valid(sea.beast) else sea.call_up(near)
	if is_instance_valid(m):
		m.global_position = Vector3(near.x, -8, near.z) + Vector3(world.data.sea_dir.x, 0, world.data.sea_dir.y) * 90.0
		m.feel(Megalodon.Mood.CHARGE)
		var h := p.health
		await _frames(900)
		_expect(p.health >= h - 0.5, "the shallows are safe")
		sea._interest = -1e9
		if not is_instance_valid(m):
			sea.beast = null
			m = sea.call_up(near) as Megalodon
		var teeth := g.pack.count(&"megalodon_tooth")
		m.take_hit(m.health * 0.6, p)
		_expect(sea.fate == "beaten" and g.pack.count(&"megalodon_tooth") > teeth, "beaten off, it leaves a tooth")
		m.take_hit(9999.0, p)
		await _frames(10)
		_expect(sea.fate == "slain" and m.dead, "it can be killed")


func _kraken() -> void:
	_expect(sea.legend == "kraken" and sea.lair != Vector3.INF, "it lives in this sea")
	var at := sea.lair
	sea.fate = "later"
	await _to(Vector3(at.x, -1.32, at.z))
	sea.fate = ""
	var b := _boat_at(at)
	sea._interest = Ocean.NOTICE
	await _frames(10)
	var k := sea.beast as Kraken
	_expect(k != null and k.arms.size() == 8, "the kraken comes, with eight arms")
	var top := 0.0
	var t := 0
	while is_instance_valid(k) and k.mood < Kraken.Mood.LOOK and t < 2400:
		await get_tree().physics_frame
		t += 1
	for i in 240:
		await get_tree().physics_frame
	for a in k.arms:
		for q in a.pts:
			top = maxf(top, q.y)
		for i in 16:
			if absf(a.pts[i].distance_to(a.pts[i + 1]) - Tentacle.SEG) > 0.02:
				_expect(false, "an arm stretches")
				break
	_expect(top > 5.0, "the arms stand %.1f m out of the water" % top)
	if _args.get("still", "") == "1":
		while is_instance_valid(k) and k.mood == Kraken.Mood.LOOK:
			await get_tree().physics_frame
		_expect(sea.fate == "spared" and b.hull > 99.0, "whoever holds still is let go")
		return
	p.god_mode = true
	k.anger()
	var acts := {}
	for i in 60 * 25:
		await get_tree().physics_frame
		for a in k.arms:
			acts[Tentacle.Act.keys()[a.act]] = true
		if b.sunk:
			break
	print("  acts: ", acts.keys(), "  hull %.0f" % b.hull)
	_expect(acts.has("RAISE") and acts.has("SLAM") and acts.has("REST"), "arms lean back, strike and rest")
	_expect(b.hull < 100.0, "a boat that stays put is hit")
	p.god_mode = true
	var guard := 0
	while k.lost < 3 and guard < 60:
		guard += 1
		var arm: Tentacle = k.arms.filter(func(a: Tentacle) -> bool: return a.alive())[0]
		k._cut(arm, 20.0)
		await _frames(6)
	_expect(k.lost == 3 and sea.fate == "beaten", "three lost arms drive it off")
	_expect(g.pack.count(&"kraken_ink") > 0, "it leaves ink behind")
	await _frames(60 * 11)
	_expect(sea.beast == null, "and is gone")


func _save() -> void:
	var at := await _into(14.0, 24.0, -6.0)
	g.pack.add(ItemStack.make(&"black_pearl", 2, 0.8))
	sea.fate = "spared"
	sea.life.lost["sea:shark:1,1"] = 1
	var b := g.boats.fetch("boat_shore")
	b.moved = true
	b.hull = 40.0
	var gone: String = world.data.pois.filter(func(q: Dictionary) -> bool: return q.type == "pearl_bed")[0].id + ":0"
	g.loot.taken[gone] = true
	world.save_game(false)
	Session.load_slot(SLOT)
	await _arrive()
	_expect(p.global_position.distance_to(Vector3(at.x, -6, at.z)) < 6.0, "the game goes on under water (%.1f m off)" % p.global_position.distance_to(Vector3(at.x, -6, at.z)))
	_expect(sea.fate == "spared" and sea.life.lost.has("sea:shark:1,1") and g.loot.taken.has(gone), "the sea remembers")
	_expect(absf(g.boats.fetch("boat_shore").hull - 40.0) < 0.1, "so does the boat")
	world.away.go_home()
	await _arrive()
	_expect(world.at_home and world.ocean == null and g.pack.count(&"black_pearl") + g.shop.delivery.count(&"black_pearl") == 2, "home again with the pearls")
	world.save_game(false)
	Session.load_slot(SLOT)
	await _arrive()
	_expect(world.at_home, "and the home save loads")


## How often a legend lives in a sea, over many seeds.
func _odds() -> void:
	for kind: String in ["coast", "deep", "temperate"]:
		for tier in [1, 2, 3]:
			var n := {}
			for i in 4000:
				var l := Ocean.decide({kind = kind, tier = tier, seed = i * 7919 + 13})
				n[l] = n.get(l, 0) + 1
			var share: float = 100.0 - n.get("", 0) / 40.0
			print("  %s %d: megalodon %.1f%%, kraken %.1f%%" % [kind, tier, n.get("megalodon", 0) / 40.0, n.get("kraken", 0) / 40.0])
			_expect(absf(share - Ocean.LEGEND_CHANCE.get(kind, [0, 0, 0])[tier - 1]) < 1.6, "%s, depth %d: a legend in %.1f%% of the seas" % [kind, tier, share])


## Every new thing exists, has a model and an icon, and is good for something.
func _goods() -> void:
	var used := {}
	var text := FileAccess.get_file_as_string("res://data/production/crafts.json") + FileAccess.get_file_as_string("res://data/cooking/recipes.json") + FileAccess.get_file_as_string("res://data/home/buildings.json") + FileAccess.get_file_as_string("res://data/alchemy/reagents.json") + FileAccess.get_file_as_string("res://data/alchemy/potions.json")
	for line in FileAccess.get_file_as_string("res://tools/data/sea_items.txt").split("\n", false):
		var id := line.get_slice("|", 0)
		var d := Items.of(StringName(id))
		var ok := d != null and ResourceLoader.exists("res://assets/models/items/%s.glb" % id) and FileAccess.file_exists("res://assets/icons/%s.png" % id)
		used[id] = text.contains("\"%s\"" % id) or text.contains("%s|" % id) or text.contains("|%s" % id) or d.category in [&"artifact", &"trade"] or d.food != &""
		if not ok or not used[id]:
			_expect(false, "%s (model %s, icon %s, used %s)" % [id, ResourceLoader.exists("res://assets/models/items/%s.glb" % id), FileAccess.file_exists("res://assets/icons/%s.png" % id), used[id]])
	_expect(used.size() == 41 or used.size() > 35, "%d goods from the sea checked" % used.size())
	for id: String in ["gill_draught", "tide_perfume", "abyss_ink"]:
		_expect(JSON.parse_string(FileAccess.get_file_as_string("res://data/alchemy/potions.json")).has(id), "%s can be brewed" % id)


func _measure(what: String, limit: float, frames := 300) -> void:
	await _frames(60)
	var t := Time.get_ticks_usec()
	var worst := 0
	for i in frames:
		var a := Time.get_ticks_usec()
		await get_tree().process_frame
		worst = maxi(worst, Time.get_ticks_usec() - a)
	var ms := (Time.get_ticks_usec() - t) / 1000.0 / frames
	_expect(ms < limit, "%s: %.2f ms per frame, worst %.1f ms" % [what, ms, worst / 1000.0])


## Script and physics cost, without drawing.
func _cost() -> void:
	p.god_mode = true
	await _to(Vector3(world.player.global_position.x, world.player.global_position.y, world.player.global_position.z))
	await _measure("camp on land", 9.0)
	var at := await _into(14.0, 24.0, -7.0)
	await _measure("kelp forest", 9.0)
	_press("sprint", true)
	_press("move_forward", true)
	await _measure("swimming fast through it", 10.0)
	_press("sprint", false)
	_press("move_forward", false)
	sea.legend = "kraken"
	sea.fate = "later"
	await _into(44.0, 110.0, -1.32)
	sea.fate = ""
	sea.call_up(p.global_position)
	await _frames(60 * 17)
	(sea.beast as Kraken).anger()
	await _measure("the kraken fights", 10.0)
	sea.legend_left(sea.beast)
	sea.legend = "megalodon"
	sea.call_up(p.global_position)
	(sea.beast as Megalodon).feel(Megalodon.Mood.STALK)
	await _measure("the megalodon circles", 10.0)


func _old() -> void:
	_expect(not world.at_home and world.ocean != null, "an expedition begun before there was a sea opens")
	_expect(g.pack.count(&"seashell") == 3 and g.pack.count(&"mussels") == 4, "with everything in the pack")
	_expect(p.global_position.y > world.data.height_at(p.global_position.x, p.global_position.z) - 0.5 and p.mode != Player.Mode.SWIM, "on dry land")
	_expect(world.data.pois.any(func(q: Dictionary) -> bool: return q.has("sea")), "and now there are places in the sea")
	world.away.go_home()
	await _arrive()
	_expect(world.at_home and g.pack.count(&"seashell") + g.shop.delivery.count(&"seashell") == 3, "the way home works")
