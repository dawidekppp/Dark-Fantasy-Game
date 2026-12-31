extends Node
## godot --headless --fixed-fps 60 res://tests/test_lands.tscn -- part=places|events|finds|gear [kind=jungle]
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
	Session.start_new(SLOT, int(_args.seed))
	await _arrive()
	await call("_" + _args.part)
	SaveManager.erase(SLOT)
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
		_expect(root != null and meshes > 0 and (chests + loose > 0 or t in ["star_stones", "hidden_glen"]), "%-16s %3d meshes, %d chests, %d loose finds, note: %s" % [t, meshes, chests, loose, world.away.finds.story_of(p).title if world.away.finds.all().has(t) else "-"])
		world.data.pois.erase(p)


func _events() -> void:
	g.journeys.trips = 30
	g.book.money = 9999
	g.journeys.regions[_args.kind] = {visits = 0, depth = 2, best = 0, last = ""}
	await _go(_args.kind, int(_args.tier))
	var h := world.away.happenings
	var data := world.data
	var before := data.pois.size()
	var bold := world.creatures.boldness
	world.env.hour = 23.0
	await _frames(30)
	for id: String in ["migration", "wisps", "hart", "star", "tremor", "aurora"]:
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
	# Follow the lights.
	var goal: Dictionary = h._goal
	h._guide = Vector3(goal.x + 5.0, 0, goal.z)
	h._start_wisps()
	var first := h._guide
	for i in 40:
		world.player.teleport(Vector3(h._guide.x, data.height_at(h._guide.x, h._guide.z) + 0.3, h._guide.z), 0.0)
		await _frames(10)
	_expect(h._guide.distance_to(first) > 15.0, "the lights lead on (%.0f m)" % h._guide.distance_to(first))
	var star: Dictionary = h.extra[0]
	await _to(star, 14.0)
	_expect(world.places._live.has(star.id) and g.loot._live.has(star.id), "the fallen star lies there and can be mined")
	world.save_game(false)
	Session.load_slot(SLOT)
	await _arrive()
	_expect(world.away.happenings.extra.size() == 2 and world.data.pois.any(func(p: Dictionary) -> bool: return p.id == star.id), "saved and loaded: the new places are still there")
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
		_expect(Gear.DOES.has(StringName(id)) or Gear.DOES.has(id), "%s does something" % id)
		g.pack.add(ItemStack.make(StringName(id), 1, 0.6))
	Gear.apply(g)
	_expect(world.player.combat.edge > 1.0 and world.player.lamp > 1.0, "blade %.2f, lamp %.2f, tread %.2f" % [world.player.combat.edge, world.player.lamp, world.player.tread])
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
