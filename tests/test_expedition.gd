extends Node
## godot --headless --fixed-fps 60 res://tests/test_expedition.tscn -- part=trip|fall|lands|loop [kind=swamp] [tier=2] [seed=7]
## Goes through the real scene changes: home, WYRUSZ, the land, the wagon, home again.

const SLOT := 94
var world: World
var g: Gameplay
var _fails := 0
var _args := {part = "trip", kind = "", tier = "1", seed = "7"}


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


func _stock(inv: Inventory) -> String:
	return ", ".join(inv.stacks.map(func(s: ItemStack) -> String: return "%s*%d" % [s.id, s.count]))


func _shelves() -> String:
	return str(g.shop.fixtures.map(func(f: ShelfFixture) -> String: return str(f.to_dict().keys())))


func _to_place(p: Dictionary, dx := 0.0) -> void:
	world.player.teleport(Vector3(p.x + dx, world.data.height_at(p.x + dx, p.z) + 0.2, p.z), 0.0)
	world.rig.snap()
	world._focus_all()
	await world.wait_until_settled()
	await _frames(70)


func _trip() -> void:
	_expect(world.at_home, "the game starts at home")
	g.ui.open_expeditions()
	for k: String in Regions.all():
		(g.ui.panel as ExpeditionPanel).choose(k)
		await get_tree().process_frame
	_expect(g.journeys.locked("temperate") == "" and g.journeys.locked("frozen") != "", "one region is open at the start, the far ones are not")
	g.ui.close()
	g.shop.storage.add(ItemStack.make(&"iron_ore", 5, 0.5))
	var shelves := _shelves()
	var store := _stock(g.shop.storage)
	var clock := world.env.day * 24.0 + world.env.hour
	await _go("temperate")
	_expect(not world.at_home and world.away != null and world.away.place.kind == "temperate", "WYRUSZ leads to another land")
	_expect(world.env.day * 24.0 + world.env.hour - clock > 0.9, "the way takes time")
	await _frames(90)
	_expect(world.player.is_on_floor(), "the player stands in the camp")
	var from := world.player.global_position
	Input.action_press("move_forward")
	await _frames(240)
	Input.action_release("move_forward")
	_expect(from.distance_to(world.player.global_position) > 8.0, "and can walk out of it (%.1f m)" % from.distance_to(world.player.global_position))
	# Gather a rich spot, open a chest.
	g.pack.max_bulk = 400.0
	var lodes := world.data.pois.filter(func(p: Dictionary) -> bool: return p.type == "lode" and p.item != "log")
	await _to_place(lodes[0])
	var item := StringName(lodes[0].item)
	var got := 0
	for n in g.loot._live[lodes[0].id].get_children():
		if n is Pickup:
			(n as Pickup).interact(world.player)
			got += 1
	await _frames(40)
	_expect(got >= 3 and g.pack.count(item) >= 3, "a rich spot gives %d %s" % [g.pack.count(item), item])
	var heart: Dictionary = g.chart.place("heart")
	await _to_place(heart, 60.0)
	_expect(g.loot._live.has("heart") and g.loot._live["heart"].find_children("*", "Hotspot", true, false).size() > 0, "%s holds closed chests" % heart.name)
	_expect(world.creatures.creatures.size() > 0, "%d animals are near" % world.creatures.creatures.size())
	# Load the wagon, save, load the file.
	world.away.hold.add(ItemStack.make(&"silver_ring", 2, 0.6))
	world.save_game(false)
	var at := world.player.global_position
	Session.load_slot(SLOT)
	await _arrive()
	_expect(not world.at_home and Vector2(at.x, at.z).distance_to(Vector2(world.player.global_position.x, world.player.global_position.z)) < 6.0, "a save in the field loads in the field, at the same spot")
	_expect(world.away.hold.count(&"silver_ring") == 2 and g.loot.taken.has("%s:0" % lodes[0].id), "with the wagon's load, and what was taken stays gone")
	world.away.open_wagon()
	await get_tree().process_frame
	_expect(g.ui.panel is ReturnPanel, "the wagon asks before it leaves")
	var n_item := g.pack.count(item)
	world.away.go_home()
	await _arrive()
	var hp := g.ui.panel as HomecomingPanel
	_expect(hp != null and hp.report.haul.size() >= 2 and "coast" in hp.report.opened , "the homecoming window lists the haul and the land that opened (%s)" % str([hp.report.haul.size(), hp.report.opened, hp.report.seen, hp.report.left] if hp else "no window"))
	g.ui.close()
	_expect(world.at_home and g.pack.count(item) == n_item, "home again with everything in the pack")
	_expect(g.shop.delivery.count(&"silver_ring") == 2, "the wagon's load is in the delivery crate")
	_expect(_shelves() == shelves and _stock(g.shop.storage) == store, "shelves and storeroom are as they were left")
	_expect(g.journeys.trips == 1 and g.journeys.locked("coast") == "", "the first return opens the next region")
	var a := g.journeys.offer("temperate", 1, 7)
	_expect(int(a.seed) != int(ExpeditionBook.new().offer("temperate", 1, 7).seed), "the same region is new ground next time")
	Session.load_slot(SLOT)
	await _arrive()
	_expect(world.at_home and g.journeys.trips == 1 and g.shop.delivery.count(&"silver_ring") == 2, "all of it survives saving and loading")


func _fall() -> void:
	g.pack.add(ItemStack.make(&"morel", 10, 0.5))
	await _go("temperate")
	world.away.hold.add(ItemStack.make(&"idol", 1, 0.5))
	world.player.hurt(500.0, "Test")
	await _arrive()
	_expect(world.at_home and world.player.health > 20.0, "a fall ends at home, alive")
	_expect(g.pack.count(&"morel") == 5, "half of what was carried is lost (%d left)" % g.pack.count(&"morel"))
	_expect(g.shop.delivery.count(&"idol") == 1 and g.journeys.trips == 0 and g.journeys.falls == 1, "the wagon's load came home, the trip does not count")


## Visits every region (or one) and looks at the camp, the great place, the edge and the animals.
func _lands() -> void:
	g.journeys.trips = 20
	g.book.money = 9999
	for k: String in ([_args.kind] if _args.kind != "" else Regions.all().keys()):
		var t := Time.get_ticks_msec()
		g.journeys.regions[k] = {visits = 0, depth = 2, best = 0, last = ""}
		await _go(k, int(_args.tier))
		var load_ms := Time.get_ticks_msec() - t
		await _frames(60)
		_expect(world.player.is_on_floor() and world.player.health > 99.0, "%s: %s, loaded in %.1f s, standing in camp" % [k, world.away.place.name, load_ms / 1000.0])
		var beasts := {}
		var stops: Array = world.data.pois.filter(func(p: Dictionary) -> bool: return p.type != "arrival")
		for i in range(0, stops.size(), 4):
			await _to_place(stops[i], 25.0)
			world.player.revive(100.0)
			for c in world.creatures.creatures:
				if is_instance_valid(c):
					beasts[String(c.def.id)] = beasts.get(String(c.def.id), 0) + 1
		_expect(beasts.size() >= 2, "   animals met: %s" % beasts)
		_expect(world.places.found.size() > 0 and world.data.pois.any(func(p: Dictionary) -> bool: return p.get("heart", false)), "   %d places and rich spots" % stops.size())
		world.player.revive(100.0)
		world.away.go_home()
		await _arrive()
		_expect(world.at_home, "   and back")


## One whole day of the game: leave, gather, come home, cook from the haul, put it on a shelf the player has moved,
## sell it to a traveller, spend the coins on a building, save and load.
func _loop() -> void:
	await _go("temperate")
	g.pack.max_bulk = 400.0
	for p: Dictionary in world.data.pois.filter(func(q: Dictionary) -> bool: return q.type == "lode"):
		await _to_place(p)
		if g.loot._live.has(p.id):
			for n in g.loot._live[p.id].get_children():
				if n is Pickup:
					(n as Pickup).interact(world.player)
			await _frames(30)
	print("      gathered: ", _stock(g.pack))
	_expect(g.pack.stacks.size() >= 2, "%d kinds of goods gathered on the expedition" % g.pack.stacks.size())
	world.away.go_home()
	await _arrive()
	# Cook with what came home; the larder of the first day has the rest.
	var kitchen := g.shop.kitchen
	var haul := g.pack.stacks.map(func(s: ItemStack) -> StringName: return s.id)
	var dish: ItemStack = null
	for r: RecipeDef in Recipes.all().values():
		if not kitchen.has_station(String(r.vessel)) or r.vessel == &"bowl" or dish:
			continue
		var use := []
		var own := 0
		for need in r.need:
			for inv: Inventory in [g.pack, g.shop.pantry, g.shop.storage]:
				var fit := inv.stacks.filter(func(s: ItemStack) -> bool: return RecipeDef.fits(need, s.id) and s.count >= int(need.n))
				if not fit.is_empty():
					use.append([inv, fit[0], int(need.n), need.get("prep", "")])
					own += 1 if fit[0].id in haul else 0
					break
		if use.size() < r.need.size() or own == 0:
			continue
		var v: KitchenVessel = kitchen.vessels[String(r.vessel)]
		for u: Array in use:
			var got: ItemStack = u[0].take(u[1], u[2])
			if u[3] != "":
				got.prep = StringName(u[3])
				got.prep_quality = 0.8
			while got.count > 0:
				var one := ItemStack.make(got.id, 1, got.quality)
				one.prep = got.prep
				one.prep_quality = got.prep_quality
				v.add(one)
				got.count -= 1
		for i in 4000:
			v.advance(0.1, 1.0)
			if i % 20 == 0 and r.stir:
				v.stir(0.8)
			if r.turn and v.turned_at < 0.0 and v.t > 0.5:
				v.turn()
			if v.t >= 1.1:
				break
		dish = kitchen.serve(String(r.vessel)).stack
	_expect(dish != null, "a dish is cooked from the haul: %s" % [str(dish.id) if dish else "none"])
	if dish == null:
		return
	# A shelf moved by the player, and only this dish for sale.
	var f := g.shop.furnishing
	_expect(f.move(f.find("shelf_a"), Vector2(-2.16, 2.68), 1, 0) == "", "the shelf is moved")
	g.shop.refurnish()
	for q in g.shop.fixtures:
		for i in q.slots.size():
			q.slots[i] = null
		q.refresh()
	var shelf: ShelfFixture = g.shop.fixtures.filter(func(q: ShelfFixture) -> bool: return q.id == "shelf_a")[0]
	shelf.put(0, dish)
	world.env.hour = 10.0
	world.env.frozen_time = true
	g.shop.set_open(true)
	var money := g.book.money
	for i in 6:
		world.townsfolk.send("buy")
	for i in 60 * 420:
		await get_tree().physics_frame
		if g.shop.customers.waiting():
			g.shop.customers.serve()
		if g.book.money > money and g.shop.customers.people.is_empty():
			break
	_expect(g.book.money > money, "a traveller from the road buys it: %d coins" % (g.book.money - money))
	# The coins and the timber go into the land.
	g.book.money += 200
	for id: StringName in [&"log", &"plank", &"nails"]:
		g.property.yard.add(ItemStack.make(id, 30, 0.5))
	var site := g.property.place("room_north", Vector2.ZERO, 0.0)
	_expect(site != null, "a back room is begun")
	site.hammer(999.0)
	await get_tree().create_timer(3.0).timeout
	_expect("north" in f.rooms, "and finished")
	money = g.book.money
	var layout := JSON.stringify(JSON.parse_string(JSON.stringify(f.to_dict())))
	world.save_game(false)
	Session.load_slot(SLOT)
	await _arrive()
	_expect(g.book.money == money and g.journeys.trips == 1 and JSON.stringify(JSON.parse_string(JSON.stringify(g.shop.furnishing.to_dict()))) == layout, "coins, trips, room and furniture are the same after loading")
	await _go("temperate")
	world.away.go_home()
	await _arrive()
	_expect("north" in g.shop.furnishing.rooms and JSON.stringify(JSON.parse_string(JSON.stringify(g.shop.furnishing.to_dict()))) == layout, "and after the next expedition")
