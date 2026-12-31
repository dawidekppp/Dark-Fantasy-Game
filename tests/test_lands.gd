extends Node
## godot --headless --fixed-fps 60 res://tests/test_lands.tscn -- part=places|events|finds|gear|walk|old [kind=jungle] [slot=71]
## What phase 5 added to the expedition lands: every kind of place is built and pays off, every event runs, saves hold.

const SLOT := 93
var world: World
var g: Gameplay
var _args := {part = "places", kind = "jungle", tier = "2", seed = "7"}
var _fails := 0


func _ready() -> void:
	if get_parent() != get_tree().root or get_tree().current_scene == self:   # Survive the scene changes: a second copy runs under the root.
		var me := (get_script() as GDScript).new() as Node
		get_tree().root.add_child.call_deferred(me)
		return
	for a in OS.get_cmdline_user_args():
		_args[a.get_slice("=", 0)] = a.get_slice("=", 1)
	await get_tree().process_frame
	Session.start_new(int(_args.get("own", SLOT)), int(_args.seed))
	await _arrive()
	await call("_" + _args.part)
	SaveManager.erase(int(_args.get("own", SLOT)))
	print("RESULT %d failures" % _fails)
	get_tree().quit(_fails)


func _expect(ok: bool, what: String) -> void:
	print("  ok   " if ok else "  FAIL ", what)
	if not ok:
		_fails += 1


## Waits for the next world to be ready.
func _arrive() -> void:
	var before := world
	while true:
		await get_tree().process_frame
		var w := get_tree().current_scene as World
		if w and w != before and w.ready_to_play:
			world = w
			g = w.gameplay
			return


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _go(kind: String, tier := 1) -> void:
	g.ui.open_expeditions(kind)
	await get_tree().process_frame
	var p := g.ui.panel as ExpeditionPanel
	p.tier = tier
	p.refresh()
	p._leave()
	await _arrive()


func _to(p: Dictionary, off := 0.0) -> void:
	world.player.teleport(Vector3(p.x + off, world.data.height_at(p.x + off, p.z) + 0.3, p.z), 0.0)
	world.rig.snap()
	world._focus_all()
	await world.wait_until_settled()
	await _frames(60)
	world.player.revive(100.0)


## Puts one of each new kind next to the camp and looks at what got built.
func _places() -> void:
	g.journeys.trips = 30
	g.book.money = 9999
	g.journeys.regions[_args.kind] = {visits = 0, depth = 2, best = 0, last = ""}
	await _go(_args.kind, int(_args.tier))
	var types: Array = WildPlaces.KINDS.keys()
	var spots := world.data.pois.filter(func(q: Dictionary) -> bool: return q.type == "lode")
	for i in types.size():
		var t: String = types[i]
		var s: Dictionary = spots[i % spots.size()]
		var p := {id = "t_" + t, type = t, name = t, x = s.x + 1.0, z = s.z + 1.0, rot = 0.7}
		if t in ["motherlode", "crater"]:
			p.merge({item = "star_iron", pieces = [1, 2], amount = 2})
		world.data.pois.append(p)
		await _to(p, 12.0)
		var root: Node3D = world.places._live.get(p.id)
		var chests := 0
		var loose := 0
		if g.loot._live.has(p.id):
			for n: Node in g.loot._live[p.id].find_children("*", "", true, false):
				chests += 1 if n is Hotspot else 0
				loose += 1 if n is Pickup else 0
		var meshes := root.find_children("*", "MeshInstance3D", true, false).size() if root else 0
		_expect(root != null and meshes > 0 and (chests + loose > 0), "%-16s %3d meshes, %d chests, %d loose finds, note: %s" % [t, meshes, chests, loose, world.away.finds.story_of(p).title if world.away.finds.all().has(t) else "-"])
		world.data.pois.erase(p)


func _events() -> void:
	g.journeys.trips = 30
	g.book.money = 9999
	g.journeys.regions[_args.kind] = {visits = 0, depth = 2, best = 0, last = ""}
	await _go(_args.kind, int(_args.tier))
	var h := world.away.happenings
	var data := world.data
	var bold := world.creatures.boldness
	world.env.hour = 23.0
	await _frames(30)
	var here := Vector2(world.player.global_position.x, world.player.global_position.z)
	for id: String in ["migration", "wisps", "hart"]:
		_expect(h.happen(id), "%s starts" % id)
		await _frames(200)
	for goal: Dictionary in [h._goal, h._hart_goal]:
		var d := Vector2(goal.x, goal.z).distance_to(here)
		_expect(d > 20.0 and d < Happenings.GUIDE_REACH and goal.type in WildPlaces.SECRET, "a guide leads to a %s, %.0f m away" % [goal.type, d])
	var before := data.pois.size()
	for id: String in ["star", "tremor", "aurora"]:
		_expect(h.happen(id), "%s starts" % id)
		await _frames(200)
	_expect(data.pois.size() == before + 2, "star and tremor made two new places")
	_expect(world.env.omen == &"aurora" and world.creatures.boldness < bold, "the sky burns green and the beasts are calmer")
	h._sky_left = 0.01
	await _frames(5)
	for id: String in ["red_moon", "ember_rain", "stillness"]:
		_expect(h.happen(id), "%s starts" % id)
		await _frames(30)
		h._sky_left = 0.01
		await _frames(5)
	_expect(world.env.omen == &"" and is_equal_approx(world.creatures.boldness, bold), "and the sky is itself again (%.2f)" % world.creatures.boldness)
	# Follow the hart, then the lights, all the way.
	var place: Dictionary = h._hart_goal
	for i in 260:
		if h._hart == null:
			break
		h._hart.home = h._hart.home.move_toward(Vector3(place.x, h._hart.home.y, place.z), 6.0)   # The animal itself is slower than this test is patient.
		world.player.teleport(Vector3(h._hart.home.x, data.height_at(h._hart.home.x, h._hart.home.z) + 0.3, h._hart.home.z), 0.0)
		for c in h._hart.members:
			c.global_position = world.player.global_position + Vector3(8, 0.5, 0)
		await _frames(4)
	_expect(h._hart == null and g.chart.knows(place.id), "the hart leads to %s and the map shows it" % place.name)
	place = h._goal
	for i in 600:
		if h._lights.is_empty():
			break
		world.player.teleport(Vector3(h._guide.x, data.height_at(h._guide.x, h._guide.z) + 0.3, h._guide.z), 0.0)
		await _frames(20)
	_expect(h._lights.is_empty() and g.chart.knows(place.id), "the lights lead to %s and the map shows it" % place.name)
	var star: Dictionary = h.extra.filter(func(q: Dictionary) -> bool: return q.type == "crater")[0]
	var made := h.extra.size()
	await _to(star, 14.0)
	_expect(world.places._live.has(star.id) and g.loot._live.has(star.id), "the fallen star lies there and can be mined")
	world.save_game(false)
	Session.load_slot(int(_args.get("own", SLOT)))
	await _arrive()
	_expect(world.away.happenings.extra.size() == made and world.data.pois.any(func(p: Dictionary) -> bool: return p.id == star.id), "saved and loaded: the new places are still there")
	world.away.go_home()
	await _arrive()
	_expect(world.at_home and Biomes._kind == "", "home again, with the biomes of home")


## Reads a note, learns from it, drinks from a well, uses what was found.
func _finds() -> void:
	g.journeys.trips = 30
	g.book.money = 9999
	g.journeys.regions[_args.kind] = {visits = 0, depth = 2, best = 0, last = ""}
	await _go(_args.kind, int(_args.tier))
	var f := world.away.finds
	var all := f.all()
	var n := 0
	for t: String in all:
		n += all[t].size()
		for s: Dictionary in all[t]:
			if s.get("recipe", "") != "" and not Recipes.all().has(StringName(s.recipe)):
				_expect(false, "%s teaches the unknown recipe %s" % [s.title, s.recipe])
	_expect(n >= 50, "%d written notes, all of them teach what exists" % n)
	_expect(not f.nearest_secret(Vector2(world.player.global_position.x, world.player.global_position.z)).is_empty(), "the land hides something")
	for id: String in ["surveyors_compass", "obsidian_knife", "star_blade", "star_lantern", "trail_boots", "ironwood_shield"]:
		_expect(Gear.DOES.has(StringName(id)) or Gear.DOES.has(id) or Arms.note(id) != "", "%s does something" % id)
		g.pack.add(ItemStack.make(StringName(id), 1, 0.6))
	Gear.apply(g)
	g._wear()
	_expect(world.player.combat.strength > 1.0 and world.player.lamp > 1.0, "blade %.2f, lamp %.2f, tread %.2f" % [world.player.combat.strength, world.player.lamp, world.player.tread])
	# Every new thing has a use: an ingredient, a reagent, a material, or something people buy.
	for id: String in JSON.parse_string(FileAccess.get_file_as_string("res://data/items/items.lands.json")):
		var d := Items.of(StringName(id))
		_expect(d.value > 0.0 and ResourceLoader.exists("res://assets/models/items/%s.glb" % id), "%s: value %.0f, with a model" % [id, d.value])
	# The seasons of sound: every sound of every biome exists and plays.
	for b: int in 9:
		for table: Dictionary in [Soundscape.CALLS[b], Soundscape.JUNGLE, Soundscape.CAVE]:
			for id: String in table:
				if not ResourceLoader.exists("res://assets/audio/%s.wav" % Soundscape.FILES.get(id, "spot/" + id)):
					_expect(false, "sound %s is missing" % id)
	_expect(world.soundscape.call_out(world.player.global_position, WorldData.Biome.MOUNTAIN, false) != "", "a call in the distance")
	for w: String in ["drizzle", "mist", "dust"]:
		world.env.set_weather(StringName(w), true)
		await _frames(20)
	_expect(world.env.weather == &"dust", "new weathers run")


## What the moonwell at home and the knife from the workshop really do.
func _gear() -> void:
	g.book.money = 9999
	var well := g.property._add("moonwell", g.property._next, Vector2(16.0, 4.0), 0.0, 1.0)
	g.property._next += 1
	g.property._take_up(well)
	_expect(g.property.has("moonwell"), "a moonwell stands at home")
	world.player.health = 40.0
	await _go("temperate", 1)
	_expect(world.player.health > 99.0 and float(g.tonics.active.get(&"moon", 0.0)) > 60.0, "whoever leaves from it arrives healthy and blessed (health %.0f, %.0f s)" % [world.player.health, g.tonics.active.get(&"moon", 0.0)])
	var rng := RandomNumberGenerator.new()
	var at := world.player.global_position + Vector3(6, 0, 0)
	var deer: Creature = world.creatures.spawn_group(Species.of(&"deer"), at, 1, "test", rng).members[0]
	var yields := [0, 0]
	for turn in 2:
		if turn == 1:
			g.pack.add(ItemStack.make(&"obsidian_knife", 1, 0.6))
		for i in 40:
			for o in world.creatures.butcher(deer):
				yields[turn] += int(o.count) if o.id == &"venison" else 0
	_expect(yields[1] >= yields[0] + 30, "the obsidian knife gets more off an animal (%d instead of %d venison from 40)" % [yields[1], yields[0]])


## Opens a save of an older version (slot=71), compares what it holds, travels to a new region with it and comes home.
func _old() -> void:
	var slot := int(_args.slot)
	var d := SaveManager.read(slot)
	_expect(not d.is_empty(), "there is an old save, written by %s" % d.get("game", "?"))
	Session.load_slot(slot)
	await _arrive()
	var away := not world.at_home
	print("      it opens %s" % ("in the land " + world.away.place.name if away else "at home"))
	var pack := _count(g.pack)
	var store := _count(g.shop.storage) + _count(g.shop.pantry) + _count(g.shop.delivery) + (_count(world.away.hold) if away else 0)
	_expect(pack == _sum(d, "pack"), "the pack holds what the file says (%d)" % pack)
	print("      money %d, %d buildings, stores %d" % [g.book.money, g.property.built_count(), store])
	if away:
		var camp: Dictionary = world.data.pois.filter(func(q: Dictionary) -> bool: return q.type == "arrival")[0]
		var gap := Vector2(camp.x - world.player.global_position.x, camp.z - world.player.global_position.z).length()
		await _frames(90)
		_expect(world.away.hold.count(&"silver_ring") == 2, "the wagon still holds its 2 silver rings (%d)" % world.away.hold.count(&"silver_ring"))
		_expect(world.player.is_on_floor(), "the player stands on the ground")
		_expect(gap < 30.0, "and wakes at the camp of the reshaped land (%.0f m from it)" % gap)
		world.away.go_home()
		await _arrive()
		g.ui.close()
	var built := g.property.built_count()
	g.journeys.trips = 30
	g.book.money += 5000
	g.journeys.regions["plains"] = {visits = 0, depth = 1, best = 0, last = ""}
	await _go("plains", 1)
	_expect(world.away.place.kind == "plains", "a new region opens for the old game")
	world.away.go_home()
	await _arrive()
	_expect(world.at_home and g.property.built_count() == built and _count(g.shop.storage) + _count(g.shop.pantry) + _count(g.shop.delivery) >= store, "home again, buildings and stores untouched")


func _count(inv: Inventory) -> int:
	return inv.stacks.reduce(func(n: int, s: ItemStack) -> int: return n + s.count, 0)


## Items in the pack as the raw file tells it.
func _sum(d: Variant, key: String) -> int:
	if d is Dictionary:
		for k: String in d:
			if k == key:
				var list: Variant = d[k].get("stacks", d[k].get("items", [])) if d[k] is Dictionary else d[k]
				var n := 0
				for s: Variant in list:
					n += int(s.get("n", s.get("count", 1))) if s is Dictionary else (int(s[1]) if s is Array else 0)
				return n
			var deep := _sum(d[k], key)
			if deep >= 0:
				return deep
	return -1


## Walks into the places one can enter: [type, start z, end z, height at the end, x]
func _walk() -> void:
	g.journeys.trips = 30
	g.book.money = 9999
	for e: Array in [["jungle", "cavern", 17.0, 0.0, 0.0], ["jungle", "ziggurat", 24.0, 6.0, 3.0], ["plains", "barrow", 16.0, -3.0, 0.0]]:
		if world.at_home or world.away.place.kind != e[0]:
			if not world.at_home:
				world.away.go_home()
				await _arrive()
				g.ui.close()
			g.journeys.regions[e[0]] = {visits = 0, depth = 2, best = 0, last = ""}
			await _go(e[0], 2)
		var p: Dictionary = world.data.pois.filter(func(q: Dictionary) -> bool: return q.type == e[1])[0]
		await _to(p)
		world.creatures.clear()
		world.creatures.active = false
		var v := Vector2(p.x, p.z) + Vector2(0, e[2]).rotated(-p.rot)
		world.player.teleport(Vector3(v.x, world.data.height_at(v.x, v.y) + 0.3, v.y), p.rot + PI)
		world.rig.yaw = p.rot
		world.rig.snap()
		await _frames(20)
		Input.action_press("move_forward")
		await _frames(420 if e[1] != "ziggurat" else 900)
		Input.action_release("move_forward")
		var at := (Vector2(world.player.global_position.x, world.player.global_position.z) - Vector2(p.x, p.z)).rotated(p.rot)
		var up := world.player.global_position.y - world.data.height_at(p.x, p.z)
		_expect(at.y < e[3] and up >= e[4] - 0.5, "%s: walked from %.0f to %.1f m, %.1f m up" % [e[1], e[2], at.y, up])
