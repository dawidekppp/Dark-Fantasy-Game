extends Node
## godot --headless --fixed-fps 60 res://tests/test_giants.tscn -- part=plans|life|fight|save [kind=elderhorn] [land=temperate]
## The giants in real expeditions: where they live, what they do all day, how they fight, what they leave, saving.

const HOME := {elderhorn = "temperate", fenstrider = "swamp", cragback = "mountain", rimefang = "frozen", shepherd = "dark", cinderwyrm = "wasteland"}
var SLOT := 80
var world: World
var g: Giant
var _fails := 0
var _args := {part = "plans", kind = "elderhorn", land = "", seed = "5", tier = "2"}
var _seen := {}


func _expect(ok: bool, what: String) -> void:
	print("  ok   " if ok else "  FAIL ", what)
	if not ok:
		_fails += 1


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		_args[a.get_slice("=", 0)] = a.get_slice("=", 1)
	SLOT = 70 + HOME.keys().find(_args.kind)
	Session.slot = SLOT
	Session.world_seed = 7
	await call("_" + _args.part)
	SaveManager.erase(SLOT)
	print("RESULT %s %s: %d failures" % [_args.part, _args.kind, _fails])
	get_tree().quit(_fails)


func _place() -> Dictionary:
	var land: String = _args.land if _args.land != "" else HOME[_args.kind]
	return {kind = land, seed = int(_args.seed), tier = int(_args.tier), hours = 1.0, name = "Test land", giant = _args.kind}


func _open() -> void:
	if world:
		world.queue_free()
		await get_tree().process_frame
		await get_tree().process_frame
	world = (load(Session.WORLD) as PackedScene).instantiate()
	add_child(world)
	while not world.ready_to_play:
		await get_tree().process_frame
	world.player.died.connect(func(why: String) -> void: print("  the player died: ", why))
	g = world.creatures.giants.list[0] if not world.creatures.giants.list.is_empty() else null


func _seconds(s: float, each := Callable()) -> void:
	for i in int(s * 60.0):
		await get_tree().physics_frame
		if each.is_valid() and i % 6 == 0:
			each.call()


func _put(p: Vector3) -> void:
	world.player.set_physics_process(false)
	var present := world.creatures.player_present
	world.creatures.player_present = false
	world.player.teleport(Vector3(p.x, maxf(world.data.height_at(p.x, p.z), world.data.water_level_at(p.x, p.z, world.data.height_at(p.x, p.z)) - 1.2) + 0.1, p.z))
	world._focus_all()
	await world.wait_until_settled()
	world.player.set_physics_process(true)
	world.player.health = 100.0
	world.creatures.player_present = present


func _beside(d: float, a := 0.0) -> Vector3:
	return g.global_position + g.forward().rotated(Vector3.UP, a) * d


# ----------------------------------------------------------------

## How often something huge turns up, and whether every round can be walked.
func _plans() -> void:
	var land: String = _args.land if _args.land != "" else "temperate"
	var n := 0
	var huge := 0
	var gen := (load("res://src/expedition/expedition_generator.gd") as GDScript)
	for tier in [1, 3]:
		for s in 2:
			var place := {kind = land, seed = 100 + s * 7 + tier, tier = tier, hours = 1.0, name = "x"}
			var data: WorldData = gen.new().generate(place, Callable())
			for id: String in Giants.all().kinds:
				if float(Giants.all().kinds[id].lands.get(land, 0)) <= 0.0:
					continue
				var t := Time.get_ticks_msec()
				var p := Giants.choose(place, data, id)
				n += 1
				var ok := not p.is_empty()
				if ok:
					var r: Array = p[0].route
					for i in r.size():
						var a := Vector2(r[i][0], r[i][2])
						var q: Array = r[(i + 1) % r.size()]
						ok = ok and Giants.way_clear(data, Species.of(StringName(id)), a, Vector2(q[0], q[2])) and a.distance_to(Vector2(data.settlement.x, data.settlement.z)) > 250.0
				_expect(ok, "%s in %s tier %d seed %d: %s, %d ms" % [id, land, tier, place.seed, "%d stops, %d m round" % [p[0].route.size(), GiantSigns._length(p[0].route)] if not p.is_empty() else "NO ROOM", Time.get_ticks_msec() - t])
			for k in 40:   # Only the dice, on one land.
				place.seed = 1000 + k
				huge += 1 if not Giants.choose(place, data).is_empty() else 0
	print("  %d of %d expeditions had something huge" % [huge, 160])


## A day in its life: it walks its round, its steps are felt, it leaves marks, it reacts to somebody nearby.
func _life() -> void:
	Session.place = _place()
	Session.arriving = true
	await _open()
	_expect(g != null, "the giant exists")
	if g == null:
		return
	world.creatures.player_present = false
	world.env.hour = 22.0 if _args.kind == "shepherd" else 10.0
	var signs := world.creatures.giants.signs
	print("  round %d stops, %d trees broken, %d old prints, %d things shed, %d sites" % [g.route.size(), signs.trees.size(), signs._prints.size(), signs.goods.size(), signs.sites.size()])
	_expect(signs._prints.size() > 40 or g.is_worm() and signs.sites.size() > 5, "a trail lies on its round")
	await _put(_beside(100.0))
	var steps := [0]
	world.creatures.heavy_step.connect(func(_a: Vector3, _s: float) -> void: steps[0] += 1)
	var from := g.global_position
	var far := [0.0]
	var worst := [0.0]
	var moods := {}
	var brain := g.brain as GiantBrain
	var time := Time.get_ticks_msec()
	await _seconds(150.0, func() -> void:
		moods[GiantBrain.Mood.keys()[brain.mood]] = true
		far[0] = maxf(far[0], g.global_position.distance_to(from))
		worst[0] = maxf(worst[0], absf(g.global_position.y - world.data.height_at(g.global_position.x, g.global_position.z)))
		world.player.health = 100.0
		if g.global_position.distance_to(world.player.global_position) > 220.0:
			world.player.teleport(_beside(90.0, PI) + Vector3.UP * 2.0))
	print("  150 s took %.1f s; went %.0f m away, %d steps, %.1f m off the ground at worst, moods %s" % [(Time.get_ticks_msec() - time) / 1000.0, far[0], steps[0], worst[0], ", ".join(moods.keys())])
	_expect(far[0] > 25.0, "it goes places")
	_expect(steps[0] > 12, "its steps are felt")
	_expect(worst[0] < 7.0, "it stays on the ground")
	# Somebody comes near.
	world.creatures.player_present = true
	brain.calm_until = 0.0
	brain.hunger = 0.8
	g.def.prey.clear()   # Nothing else to chase for the moment.
	if brain.mood == GiantBrain.Mood.SLEEP:
		g.lying = false
		brain._mood(GiantBrain.Mood.ROAM)
	g.set_physics_process(false)   # It waits until the ground there is built, or it has walked off or into the player.
	await _put(_beside({elderhorn = 34.0, shepherd = 45.0, fenstrider = 27.0, rimefang = 88.0, cinderwyrm = 60.0}.get(_args.kind, 50.0)))
	g.set_physics_process(true)
	if not g.is_worm():   # Whatever it was busy with, it starts fresh.
		brain.target = null
		brain.hunger = 0.8
		brain.calm_until = 0.0
		brain._mood(GiantBrain.Mood.ROAM)
	moods.clear()
	var start := g.global_position.distance_to(world.player.global_position)
	var line: Array[String] = []
	var hurt := [0.0]
	await _seconds(45.0, func() -> void:
		var m: String = GiantBrain.Mood.keys()[brain.mood]
		if line.is_empty() or line[-1].get_slice(" ", 0) != m:
			line.append("%s %.0fm" % [m, g.global_position.distance_to(world.player.global_position)])
		moods[m] = true
		hurt[0] = maxf(hurt[0], 100.0 - world.player.health)
		world.player.health = 100.0
		if _args.kind == "cinderwyrm":   # It only follows feet.
			world.creatures.player_noise = 1.3
			world.player.velocity.x = 5.0)
	print("  near it: %s; worst wound %.0f, distance %.0f to %.0f m" % [", ".join(line), hurt[0], start, g.global_position.distance_to(world.player.global_position)])
	var want: Dictionary = {elderhorn = ["WATCH"], fenstrider = ["LEAVE"], cragback = ["WATCH", "WARN", "CHARGE"], rimefang = ["STALK", "WARN", "CHARGE"], shepherd = ["WATCH"], cinderwyrm = ["SEEK", "WARN", "UP"]}
	for m: String in want[_args.kind]:
		_expect(moods.has(m), "it answers with %s" % m)
	if _args.kind in ["elderhorn", "shepherd", "fenstrider"]:
		_expect(hurt[0] < 1.0, "nobody who keeps away is harmed")
	_expect(hurt[0] < 99.0, "no single blow kills")


## Its blows can be walked out of, it gives in, it can be brought down, and the carcass yields everything.
func _fight() -> void:
	Session.place = _place()
	Session.arriving = true
	await _open()
	world.env.hour = 22.0 if _args.kind == "shepherd" else 10.0
	await _put(_beside(g.def.radius + 6.0))
	g.lying = false
	if g.is_worm():
		(g.brain as GiantBrain)._surface(false)
		await _seconds(3.5)
	var hits: Array = []
	var at_foot := g.hit_point(world.player.global_position)
	var dir := (at_foot - world.player.global_position).slide(Vector3.UP).normalized()
	world.player.teleport(at_foot - dir * (g.hit_radius() + 1.0) + Vector3.UP * 0.5)
	var before := g.health
	hits = world.creatures.player_strike(world.player.global_position, dir, 1.75, 17.0)
	_expect(g in hits and g.health < before, "a sword reaches its foot, or its trunk")
	var landed := [0]
	var wounds := [0.0]
	g.struck_ground.connect(func(_a: Vector3, _r: float) -> void: landed[0] += 1)
	var last := [100.0]
	var line: Array[String] = []
	await _seconds(40.0, func() -> void:   # Standing there and taking it.
		var m := "%s %.0fm" % [GiantBrain.Mood.keys()[(g.brain as GiantBrain).mood], g.global_position.distance_to(world.player.global_position)]
		if line.is_empty() or line[-1].get_slice(" ", 0) != m.get_slice(" ", 0):
			line.append(m)
		if world.player.health < last[0]:
			wounds[0] = maxf(wounds[0], last[0] - world.player.health)
		world.player.health = 100.0
		last[0] = 100.0
		world.player.velocity.x = 3.0
		g.brain.on_hurt(world.player) if g.brain.target == null and not g.buried else null)
	print("  %s: %d blows landed, the worst took %.0f of 100" % [", ".join(line), landed[0], wounds[0]])
	_expect(landed[0] > 0, "it strikes back")
	_expect(wounds[0] < 93.0, "no blow kills a healthy person")
	# Badly hurt it gives in.
	var pick := func() -> int: return world.gameplay._drops.size()
	var lay: int = pick.call()
	if g.buried:
		g.bury(false)
	g.take_hit(g.health - g.def.health * 0.2, world.player)
	_expect(g.plan.get("yielded", false) and pick.call() > lay, "badly hurt it gives in and leaves %d things" % (pick.call() - lay))
	world.creatures.player_present = false
	await _seconds(4.0)
	if g.buried:
		g.bury(false)
	g.take_hit(99999.0, world.player)
	_expect(g.dead and g.lying, "it can be brought down")
	await _seconds(7.0)
	lay = pick.call()
	var reach := 0
	for i in g._cuts.size():
		var h := g._cuts[i]
		reach += 1 if absf(h.global_position.y - world.data.height_at(h.global_position.x, h.global_position.z)) < 0.5 else 0
		if h.interact_prompt(world.player) != "":
			h.interact(world.player)
	_expect(reach == g._cuts.size(), "every part of the carcass is within reach")
	var total := 0
	for v: Vector3 in g.def.drops.values():
		total += int(v.x)
	var got := 0
	for p: Pickup in world.gameplay._drops.slice(lay):
		got += p.stack.count
	_expect(got >= total, "the carcass yields %d pieces, at least %d expected" % [got, total])
	_expect(g._cuts.all(func(h: Hotspot) -> bool: return h.interact_prompt(world.player) == ""), "and nothing twice")


## The same land with the same giant after loading: place, wounds, marks, and the road home.
func _save() -> void:
	Session.place = _place()
	Session.arriving = true
	await _open()
	g.health = g.def.health * 0.62
	await _put(_beside(60.0))
	await _seconds(2.0)
	var giants := world.creatures.giants
	giants.told["track:x"] = true
	if not giants.signs.goods.is_empty():
		giants.signs.goods[0][3] = 1
	var at := g.global_position
	var trees := giants.signs.trees.size()
	var goods := giants.signs.goods.duplicate(true)
	world.save_game(false)
	Session.load_data(SLOT)
	await _open()
	giants = world.creatures.giants
	_expect(g != null and g.global_position.distance_to(at) < 12.0, "it is where it was")
	_expect(absf(g.health / g.def.health - 0.62) < 0.05, "with the same wounds")
	_expect(giants.signs.trees.size() == trees and trees > 0 or g.is_worm() or trees == 0, "%d broken trees again" % trees)
	_expect(giants.signs.goods.size() == goods.size() and (goods.is_empty() or int(giants.signs.goods[0][3]) == 1), "what was picked up stays gone")
	_expect(giants.told.has("track:x"), "hints are not repeated")
	if g.buried:
		g.bury(false)
	g.take_hit(99999.0, world.player)
	await _seconds(1.0)
	(g._cuts[0] as Hotspot).interact(world.player)
	world.save_game(false)
	Session.load_data(SLOT)
	await _open()
	_expect(g != null and g.dead and g.lying and (g.plan.cuts[0] as Dictionary).is_empty() and not (g.plan.cuts[1] as Dictionary).is_empty(), "the carcass lies there, half cut up")
	# A save from before there were giants.
	var old := SaveManager.read(SLOT)
	old.expedition.creatures.erase("giants")
	Session.save_data = old
	Session.arriving = false
	await _open()
	_expect(world.ready_to_play and world.creatures.giants != null, "a save without giants still opens")
