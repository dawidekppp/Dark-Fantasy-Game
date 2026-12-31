extends Node
## godot --headless --fixed-fps 60 res://tests/test_home.tscn -- part=land|build|inside|people|save    The permanent property.

const SLOT := 95
var world: World
var g: Gameplay
var _fails := 0


func _ready() -> void:
	Session.slot = SLOT
	Session.world_seed = 7
	var part := "land"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("part="):
			part = a.trim_prefix("part=")
		elif a.begins_with("seed="):
			Session.world_seed = int(a.trim_prefix("seed="))
	await _open()
	await call("_" + part)
	SaveManager.erase(SLOT)
	print("RESULT %d failures" % _fails)
	get_tree().quit(_fails)


func _expect(ok: bool, what: String) -> void:
	print("  ok   " if ok else "  FAIL ", what)
	if not ok:
		_fails += 1


func _open() -> void:
	if world:
		world.queue_free()
		await world.tree_exited
	world = (load(Session.WORLD) as PackedScene).instantiate()
	add_child(world)
	while not world.ready_to_play:
		await get_tree().process_frame
	g = world.gameplay


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _land() -> void:
	var d := world.data
	_expect(world.at_home, "the game starts at home")
	var low := INF
	var high := -INF
	for i in 24:
		for r: float in [10.0, 30.0, 45.0, 58.0]:
			var h := d.height_at(cos(i * TAU / 24.0) * r, sin(i * TAU / 24.0) * r)
			low = minf(low, h)
			high = maxf(high, h)
	_expect(high - low < 1.5, "the yard is level (%.2f m)" % (high - low))
	var ring := INF
	for i in 72:
		var a := i * TAU / 72.0
		var top := -INF
		for r in range(280, 900, 20):
			top = maxf(top, d.height_at(cos(a) * r, sin(a) * r))
		ring = minf(ring, top)
	print("       lowest point of the ring: %.0f m above the yard" % (ring - HomeGenerator.LEVEL))
	_expect(d.lakes.size() == 1 and d.water_level_at(d.lakes[0].cx, d.lakes[0].cz, d.height_at(d.lakes[0].cx, d.lakes[0].cz)) > 0.0, "the pond holds water")
	_expect(d.bridges.size() >= 1, "a bridge carries the road over the brook")
	_expect(world.player.global_position.distance_to(g.shop.global_position) < 25.0, "the player stands near the shop")
	await _frames(60)
	_expect(world.player.is_on_floor(), "on firm ground")


func _hold(times: int, what: Structure) -> void:
	for i in times:
		if is_instance_valid(what) and not what.is_finished():
			what.hammer(1.0)
	await _frames(20)


func _raise(kind: String, x: float, z: float, yaw := 0.0) -> Structure:
	var s := g.property.place(kind, Vector2(x, z), yaw)
	_expect(s != null, "%s marked out (%s%s)" % [kind, g.property.problem(kind), g.property.blocked(kind, Vector2(x, z), yaw)])
	if s:
		await _hold(int(s.def.work) + 1, s)
	return s


func _rich() -> void:
	g.book.money = 20000
	g.property.land = 1
	g.property.yard.max_stacks = 9999
	for id: StringName in [&"log", &"plank", &"nails", &"clay", &"reed_bundle", &"linen"]:
		g.property.yard.max_bulk = 99999.0
		g.property.yard.add(ItemStack.make(id, 900, 0.5))
	g.book.reputation = 500.0


func _build() -> void:
	var p := g.property
	_expect(p.built_count() == 0 and g.book.tier == 0 and g.shop.fixtures.size() == 2, "the land is empty but for a hut with two shelves")
	_expect(p.problem("sawmill") != "", "a poor owner cannot build a sawmill (%s)" % p.problem("sawmill"))
	_expect(p.problem("shop_house") != "", "nor a larger shop (%s)" % p.problem("shop_house"))
	# Fell a tree with the real hotspot.
	var trees := g.lumber.trees_near(Vector2.ZERO, 130.0)
	_expect(not trees.is_empty(), "%d trees stand near the yard" % trees.size())
	var t := trees[0]
	world.player.teleport(world.data.ground(t.at + Vector3(1.3, 0, 0)) + Vector3(0, 0.1, 0), 0.0)
	await _frames(40)
	var before := p.yard.count(&"log")
	_expect(g.lumber._prompt() != "", "a tree can be felled")
	for i in Lumber.STROKES:
		g.lumber._cut()
	await _frames(30)
	_expect(p.yard.count(&"log") > before, "it gives logs (%d)" % p.yard.count(&"log"))
	_expect(g.lumber.trees_near(Vector2.ZERO, 130.0).size() == trees.size() - 1, "and it is gone")
	_rich()
	_expect(p.blocked("sawmill", Vector2(0, -19), 0.0) != "" and p.blocked("sawmill", Vector2(0, 13), 0.0) != "" and p.blocked("sawmill", Vector2(70, 0), 0.0) != "", "nothing goes on the shop, the road or outside the land")
	var coins := g.book.money
	var saw := await _raise("sawmill", 17, -1.5, -0.4)
	_expect(g.book.money == coins - 140, "it was paid")
	_expect(saw.is_finished() and g.production.works.sawmill.owned, "the finished sawmill can be used")
	_expect(p.blocked("mill", Vector2(17, -1.5), 0.0) != "", "nothing goes on top of it")
	await _frames(30)
	g.ui.open_craft("sawmill")
	var v := g.ui.station as CraftView
	g.pack.add(ItemStack.make(&"log", 2, 0.5))
	_expect(v != null and v.begin(v.place.available()[0]), "work at the saw begins")
	g.ui.close()
	_expect(p.move(saw, Vector2(-18, -28), 0.7), "the sawmill moves")
	await _frames(20)
	_expect(g.sites.saw.global_position.distance_to(saw.global_position) < 2.0, "the saw went along")
	var field := await _raise("field", 21, -24)
	_expect(field != null and g.production.works.field.beds.size() == 12, "a field with beds")
	g.pack.add(ItemStack.make(&"carrot", 2, 0.5))
	g.sites._bed_action(g.production.works.field, 0)
	_expect(g.production.works.field.beds[0].crop != &"", "something is sown (%s)" % g.production.works.field.beds[0].crop)
	_expect(g.shop.kitchen.stage == "camp" and not g.shop.kitchen.has_station("oven"), "the kitchen is a campfire")
	await _raise("cookhouse", -17, -5, 0.5)
	_expect(g.shop.kitchen.stage == "cookhouse" and g.shop.kitchen.has_station("oven"), "the cookhouse brings an oven")
	for k: String in ["pot", "pan", "oven", "bowl", "board"]:
		g.ui.open_station(k)
		await _frames(3)
		g.ui.close()
	g.shop.fixtures[0].put(2, ItemStack.make(&"rope", 2, 0.5))
	var house := p.place("shop_house", Vector2.ZERO, 0.0)
	_expect(house != null, "a larger shop is begun")
	await _hold(30, house)
	while world.hud._fade.modulate.a > 0.01 if "_fade" in world.hud else false:
		await get_tree().process_frame
	await _frames(200)
	_expect(g.book.tier == 1 and g.shop.fixtures.size() == 3, "the shop is a house now")
	_expect(g.shop.stocks(&"rope"), "the goods are still on the shelf")
	await _hold(40, p.place("shop_tall", Vector2.ZERO, 0.0))
	await _frames(200)
	_expect(g.book.tier == 2 and p.beds() == 2, "with an upper floor")
	# Up the stair.
	world.player.teleport(g.shop.to_global(Vector3(6.1, 0.3, 3.4)), PI)
	world.rig.yaw = 0.0
	Input.action_press("move_forward")
	await _frames(330)
	Input.action_release("move_forward")
	var l := g.shop.to_local(world.player.global_position)
	_expect(l.y > 3.2, "the stair can be climbed (%s)" % l)
	world.rig.yaw = PI / 2
	world.player.teleport(g.shop.to_global(Vector3(6.1, 3.6, -4.0)), PI)
	Input.action_press("move_forward")
	await _frames(100)
	Input.action_release("move_forward")
	l = g.shop.to_local(world.player.global_position)
	_expect(l.x < 4.5 and l.y > 3.2, "and the door leads in (%s)" % l)
	var logs := p.yard.count(&"log")
	_expect(p.tear_down(saw) and not g.production.works.sawmill.owned and p.yard.count(&"log") > logs, "the sawmill comes down again and gives timber back")
	var all := 0
	for k: String in Property.catalogue():
		if Property.catalogue()[k].has("shop") or p.amount(k) >= int(Property.catalogue()[k].max):
			continue
		p.land = 2
		var done := false
		for r in range(12, 58, 3):
			for a in 24:
				var at := Vector2.from_angle(a * TAU / 24.0) * r + Property.CENTRE
				if not done and p.blocked(k, at, a * 0.5) == "":
					var s := p._add(k, p._next, at, a * 0.5, 0.0)
					p._next += 1
					p._clear_ground(s)
					await _frames(2)
					s.hammer(99.0)
					done = s.is_finished()
		all += 1 if done else 0
		if not done:
			_expect(false, "%s finds a place" % k)
	await _frames(120)
	print("       %d more kinds stand, charm %.2f, beds %d, storage %.0f l" % [all, p.charm(), p.beds(), g.shop.storage.max_bulk])
	_expect(p.has("lamps") == false and p.has("guests") and p.has("market"), "effects count")


func _people() -> void:
	world.env.hour = 9.0
	var town := world.townsfolk
	await _frames(900)
	_expect(town.active and town.nav.baked, "the yard can be walked")
	_expect(g.production.people.is_empty(), "nobody works or waits here at the beginning")
	var near := 0
	for i in 60 * 60:
		await get_tree().physics_frame
		near = maxi(near, town.travellers.size())
	print("       most people on the road in a minute: %d" % near)
	_expect(near <= 4, "the road is quiet")
	# A traveller becomes a customer and goes on afterwards.
	for f in g.shop.fixtures:
		for i in f.slots.size():
			if f.slots[i] == null:
				f.put(i, ItemStack.make([&"bread", &"candle", &"meat_stew", &"rope", &"bandage", &"apple"][i % 6], 4, 0.6))
	world.player.teleport(g.shop.to_global(Vector3(1.2, 0.5, 0.0)), 0.0)
	g.shop.set_open(true)
	var money := g.book.money
	var t := town.send("buy", "", 30.0)
	var was_in := false
	for i in 60 * 450:
		await get_tree().physics_frame
		was_in = was_in or t.step == Traveller.Step.IN_SHOP
		if g.shop.customers.waiting():
			g.shop.customers.serve()
		if not town.travellers.has(t):
			break
	_expect(was_in, "somebody from the road came into the shop")
	_expect(not town.travellers.has(t), "and went on along the road (step %d at %s, walking %s, way %d)" % [t.step, t.body.global_position if is_instance_valid(t.body) else Vector3.ZERO, is_instance_valid(t.body) and t.body.walking, t.way.size()])
	print("       earned %d, visits %d" % [g.book.money - money, g.book.today().visits])
	# Work needs a bed.
	_rich()
	_expect(g.production.staff_limit() == 0, "nobody stays without a bed")
	await _raise("cottage_a", -20, -26, 0.8)
	_expect(g.production.staff_limit() == 2, "a cottage gives two")
	world.env.hour = 8.0
	var w := g.production.meet("carpenter")
	await _frames(300)
	_expect(w.body() != null, "somebody comes and asks for work")
	_expect(g.production.hire(w, "builder"), "a builder is hired (%s)" % g.production.hire_problem(w, "builder"))
	var site := g.property.place("sawmill", Vector2(18, -2), -0.4)
	for i in 60 * 420:
		await get_tree().physics_frame
		if site.is_finished():
			break
	_expect(site.is_finished(), "and raises the sawmill alone (%.1f of %s, %s)" % [site.done if "done" in site else -1.0, site.def.work, w.note])
	world.env.hour = 9.0
	var saw := g.production.meet("carpenter")
	_expect(g.production.hire(saw, "sawyer"), "a sawyer is hired")
	g.production.works.sawmill.input.add(ItemStack.make(&"log", 4, 0.5))
	g.production.works.sawmill.add_order(&"plank", 2)
	for i in 60 * 200:
		await get_tree().physics_frame
		if g.production.works.sawmill.made > 0:
			break
	_expect(g.production.works.sawmill.made > 0, "and saws planks (%s)" % saw.note)


func _save() -> void:
	_rich()
	await _raise("sawmill", 17, -1.5, -0.4)
	await _raise("cottage_b", -20, -26, 0.8)
	await _raise("cookhouse", -17, -5, 0.5)
	var half := g.property.place("field", Vector2(21, -24), 0.0)
	half.hammer(3.0)
	g.property.buy_land()
	g.production.hire(g.production.meet("porter"), "carrier")
	g.shop.fixtures[1].put(3, ItemStack.make(&"rope", 3, 0.7))
	g.shop.storage.add(ItemStack.make(&"iron_ore", 5, 0.4))
	g.production.works.sawmill.input.add(ItemStack.make(&"log", 3, 0.5))
	g.production.works.sawmill.add_order(&"plank", 4)
	g.shop.kitchen.vessels.pot.add(ItemStack.make(&"carrot", 2, 0.5))
	await _frames(10)
	var before := JSON.stringify(_essence())
	world.save_game(false)
	Session.save_data = SaveManager.read(SLOT)
	await _open()
	await _frames(5)
	_same(before, "loading brings everything back")
	# Away and home again without the expedition itself.
	var snap: Dictionary = JSON.parse_string(JSON.stringify(world.snapshot()))
	Session.save_data = snap
	Session.arriving = true
	Session.report = {}
	await _open()
	await _frames(5)
	_same(before, "coming home finds everything as it was")
	_expect(world.player.global_position.distance_to(HomeYard.sign_point(world.data)) < 3.0, "the player stands at the signpost")


func _same(before: String, what: String) -> void:
	var now := JSON.stringify(_essence())
	_expect(now == before, what)
	if now != before:
		for i in now.length():
			if i >= before.length() or now[i] != before[i]:
				print("       was ", before.substr(maxi(i - 60, 0), 160), "\n       now ", now.substr(maxi(i - 60, 0), 160))
				break


func _essence() -> Dictionary:
	var d := g.home_to_dict()
	var shelves := {}
	for f in g.shop.fixtures:
		shelves[f.id] = f.slots.map(func(s: ItemStack) -> String: return "%s %d" % [s.id, s.count] if s else "")
	var inv := func(i: Inventory) -> Array: return i.stacks.map(func(s: ItemStack) -> String: return "%s %d" % [s.id, s.count])
	return JSON.parse_string(JSON.stringify({built = d.property.all.map(func(e: Dictionary) -> String: return "%s %.2f %.2f %.2f %.2f" % [e.kind, e.x, e.z, e.yaw, e.done]), land = g.property.land, yard = inv.call(g.property.yard), shelves = shelves, storage = inv.call(g.shop.storage), pantry = inv.call(g.shop.pantry), saw = inv.call(g.production.works.sawmill.input),
		orders = g.production.works.sawmill.queue.map(func(o: Dictionary) -> String: return "%s %d" % [o.id, o.left]), staff = g.production.staff().map(func(w: Worker) -> String: return "%d %s" % [w.id, w.trade]), money = g.book.money, tier = g.book.tier, limit = g.shop.storage.max_bulk, stage = g.shop.kitchen.stage, pot = g.shop.kitchen.vessels.pot.count()}))


## The inside: every start layout is sound, furniture moves, rooms are added, customers use a shelf in the new room.
func _inside() -> void:
	var f := g.shop.furnishing
	_rich()
	for t in 3:
		g.book.tier = t
		g.shop.rebuild()
		var bad := PackedStringArray()
		for p in f.pieces:
			if f.blocked(p) != "":
				bad.append("%s: %s" % [p.id, f.blocked(p)])
		_expect(bad.is_empty(), "size %d is furnished soundly %s" % [t, bad])
		_expect(g.shop.layout.queue.size() >= 4 and g.shop.layout.queue.all(g.shop.layout.is_free), "   %d people can queue" % g.shop.layout.queue.size())
	g.book.tier = 0
	f.tier = 0
	f.pieces = Furnishing.start(0)
	f.spare.clear()
	g.shop.rebuild()
	g.shop.fixtures[0].put(2, ItemStack.make(&"rope", 3, 0.5))
	# The planning view, as with the mouse.
	world.player.teleport(g.shop.to_global(Vector3(0, 0.45, 2.0)), 0.0)
	await _frames(5)
	g.ui.open_plans()
	var v := g.ui.station as FurnishView
	_expect(v != null, "the plans open inside the shop")
	v.take_up(f.find("shelf_a"))
	v.at = Vector2(0, 3.4)
	v.turn = 0
	_expect(not v.set_down(), "a shelf cannot stand in the door (%s)" % v._why)
	v.at = Vector2(-0.8, 1.0)
	v.turn = 0
	_expect(not v.set_down(), "nor cut off the shop (%s)" % v._why)
	v.at = Vector2(-2.16, 2.65)
	v.turn = 1
	var ok := v.set_down()
	_expect(ok, "but it can move along the wall (%s)" % v._why)
	_expect(g.shop.fixtures.any(func(q: ShelfFixture) -> bool: return q.slots[2] != null and q.slots[2].id == &"rope"), "its goods came along")
	var money := g.book.money
	v.choose("stool")
	v.at = Vector2(-2.19, -1.0)
	_expect(v.set_down() and g.book.money == money - 6, "a stool is bought (%s)" % v._why)
	g.ui.close()
	# A room behind, then the house, which carries it along.
	var saw := g.property.place("room_north", Vector2.ZERO, 0.0)
	_expect(saw != null, "a back room is marked out")
	await _hold(12, saw)
	await _frames(160)
	_expect("north" in f.rooms and f.find("bed").z < -2.1, "it stands, and the bed moved out of the new doorway (%s)" % f.find("bed"))
	await _walk_to(Vector3(0.85, 0.4, -0.9), Vector3(0.85, 0, -3.4), "through the doorway into the back room")
	await _hold(40, g.property.place("shop_house", Vector2.ZERO, 0.0))
	await _frames(260)
	_expect(g.book.tier == 1 and "north" in f.rooms and f.pieces.any(func(p: Dictionary) -> bool: return p.id.begins_with("stool_n")), "the house keeps the room and the stool")
	var bad := f.pieces.filter(func(p: Dictionary) -> bool: return f.blocked(p) != "").map(func(p: Dictionary) -> String: return "%s: %s" % [p.id, f.blocked(p)])
	_expect(bad.is_empty(), "everything stands well %s" % [bad])
	await _walk_to(Vector3(0.85, 0.4, -4.4), Vector3(0.85, 0, -7.6), "through the house into it")
	await _hold(14, g.property.place("room_west", Vector2.ZERO, 0.0))
	await _frames(160)
	_expect("west" in f.rooms, "a side room")
	await _walk_to(Vector3(-3.6, 0.4, 1.25), Vector3(-7.4, 0, 1.25), "into the side room")
	var why := f.add("shelf", Vector2(-9.3, 1.2), 1, 0)
	_expect(why == "", "a shelf stands at its far wall (%s)" % why)
	g.shop.refurnish()
	for q in g.shop.fixtures:
		for i in q.slots.size():
			q.slots[i] = null
		q.refresh()
	var far: ShelfFixture = g.shop.fixtures[-1]
	for i in 9:
		far.put(i, ItemStack.make([&"bread", &"candle", &"apple"][i % 3], 6, 0.7))
	world.env.hour = 10.0
	g.shop.set_open(true)
	var sold: int = g.book.today().sold
	for i in 5:
		g.shop.customers.send()
	var deep := 0.0
	for i in 60 * 80:
		await get_tree().physics_frame
		for c in g.shop.customers.people:
			deep = minf(deep, c.at().x)
		if g.shop.customers.waiting():
			g.shop.customers.serve()
	_expect(deep < -7.0 and g.book.today().sold > sold, "customers walk in there and buy (%.1f, %d sold)" % [deep, g.book.today().sold - sold])
	_expect(g.shop.customers.people.is_empty(), "and all find the way out")
	var before := JSON.stringify(f.to_dict())
	world.save_game(false)
	Session.save_data = SaveManager.read(SLOT)
	await _open()
	f = g.shop.furnishing
	_expect(JSON.stringify(JSON.parse_string(JSON.stringify(f.to_dict()))) == JSON.stringify(JSON.parse_string(before)), "rooms and furniture survive a save")
	_expect(g.shop.fixtures[-1].slots.any(func(s: ItemStack) -> bool: return s != null), "with the goods on the new shelf")


func _walk_to(from: Vector3, to: Vector3, what: String) -> void:
	world.player.set_physics_process(true)
	world.player.controls_enabled = true
	world.player.teleport(g.shop.to_global(from), 0.0)
	await _frames(20)
	var d := g.shop.to_global(to) - world.player.global_position
	world.rig.yaw = atan2(-d.x, -d.z)
	Input.action_press("move_forward")
	for i in 200:
		await get_tree().physics_frame
		if Vector2(g.shop.to_local(world.player.global_position).x - to.x, g.shop.to_local(world.player.global_position).z - to.z).length() < 0.5:
			break
	Input.action_release("move_forward")
	var l := g.shop.to_local(world.player.global_position)
	_expect(Vector2(l.x - to.x, l.z - to.z).length() < 0.6 and l.y > 0.2 and g.shop.is_inside(world.player.global_position), "%s (%s)" % [what, l])
