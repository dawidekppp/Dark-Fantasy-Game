extends "res://tests/test_play.gd"
## godot --headless --fixed-fps 60 res://tests/test_shop.tscn    Items, shelves, customers, cooking and saving in the real scene.

var g: Gameplay


func _ready() -> void:
	Session.slot = SLOT if OS.get_cmdline_user_args().has("part=save") else 96
	Session.world_seed = 7
	await _open()
	g = world.gameplay
	world.env.hour = 9.0
	world.env.set_weather(&"clear", true)
	if OS.get_cmdline_user_args().has("part=cooking"):
		await _cooking()
		_windows()
	elif OS.get_cmdline_user_args().has("part=save"):
		await _save_all()
		await _old_save()
	else:
		await _items()
		await _selling()
	SaveManager.erase(SLOT)
	print("RESULT %d failures" % _fails)
	get_tree().quit(_fails)


func _shop_go(x: float, z: float) -> void:
	var p := g.shop.to_global(Vector3(x, ShopLayout.F + 0.1, z))
	world.player.set_physics_process(false)
	world.player.teleport(p)
	world._focus_all()
	await world.wait_until_settled()
	world.player.set_physics_process(true)
	await _frames(30)


## Walks from the square up the steps, through the door and into the room.
func _walk_in() -> void:
	await _go(g.shop.to_global(Vector3(0, 0, 10.0)).x, g.shop.to_global(Vector3(0, 0, 10.0)).z)
	g.shop.set_door(true)
	await _frames(60)
	world.rig.yaw = g.shop.global_rotation.y
	Input.action_press("move_forward")
	await _frames(240)
	Input.action_release("move_forward")
	var l := g.shop.to_local(world.player.global_position)
	_expect(l.z < 2.5 and absf(l.y - ShopLayout.F) < 0.1, "player walks up the steps and through the door (ends at %s)" % l)
	world.rig.yaw += PI
	Input.action_press("move_forward")
	await _frames(240)
	Input.action_release("move_forward")
	l = g.shop.to_local(world.player.global_position)
	_expect(l.z > 7.0, "and out again (ends at %s)" % l)
	# Through the inner opening into the kitchen.
	await _shop_go(0.85, 1.0)
	world.rig.yaw = g.shop.global_rotation.y
	Input.action_press("move_forward")
	await _frames(90)
	Input.action_release("move_forward")
	l = g.shop.to_local(world.player.global_position)
	_expect(l.z < -2.0, "and into the kitchen (ends at %s)" % l)


func _items() -> void:
	await _walk_in()
	await _shop_go(0.0, 1.0)
	var y := g.shop.to_local(world.player.global_position).y
	_expect(absf(y - ShopLayout.F) < 0.08, "player stands on the shop floor (%.2f)" % y)
	_expect(g.shop.is_inside(world.player.global_position), "shop knows the player is inside")
	var d := g.drop_item(&"iron_ore", 3, world.player.global_position + Vector3(0.5, 0.3, 0))
	await _frames(20)
	d.interact(world.player)
	await _frames(5)
	_expect(g.pack.stacks.any(func(s: ItemStack) -> bool: return s.id == &"iron_ore" and s.count == 3), "dropped ore can be picked up")
	g.set_hands(ItemStack.make(&"statue", 1, 0.5))
	await _frames(3)
	_expect(world.player.arms_full, "a statue fills both arms")
	g.set_hands(null)
	# Forage around the settlement.
	await _go(world.data.settlement.x + 160.0, world.data.settlement.z + 40.0)
	await _frames(60)
	var spots := get_tree().get_nodes_in_group("interactable").filter(func(x: Node) -> bool: return x is Node3D and x.global_position.distance_to(world.player.global_position) < 90.0)
	_expect(spots.size() > 2, "things to gather near the village: %d" % spots.size())
	var kinds := {}
	for s: Node in spots.slice(0, 12):
		kinds[s.interact_prompt(world.player)] = 1
	print("      ", kinds.keys())


func _selling() -> void:
	await _shop_go(3.3, -0.5)
	var book := g.book
	var money := book.money
	var ids: Array[StringName] = [&"bread", &"healing_herb", &"honey", &"rabbit_pelt", &"apple", &"iron_ore", &"candle", &"cheese"]
	var k := 0
	for f in g.shop.fixtures:
		if not f.enabled:
			continue
		for i in f.slots.size():
			var id := ids[k % ids.size()]
			if Items.has(id):
				f.put(i, ItemStack.make(id, 6, 0.6))
			k += 1
	_expect(g.shop.stock_kinds() >= 3, "%d kinds of goods stand on the shelves" % g.shop.stock_kinds())
	g.shop.set_open(true)
	var states := {}
	var through := 0
	var worst := ""
	var samples := 0
	var layout := g.shop.layout
	for wave in 6:
		g.shop.customers.send()
	for i in 60 * 110:
		await get_tree().physics_frame
		if g.shop.customers.waiting() and i % 50 == 0 and i < 60 * 50:
			g.shop.customers.serve()   # Later customers have to use the coin box.
		if i % 10 == 0:
			for c in g.shop.customers.people:
				states[Customer.State.keys()[c.state]] = 1
				var p := c.at()
				samples += 1
				for name_id in ShopLayout.SOLIDS:
					var s: Array = ShopLayout.SOLIDS[name_id]
					if name_id in ["shelf_b", "shelf_c"] and not book.has(StringName(name_id)):
						continue
					if absf(p.x - s[0]) < s[2] * 0.5 + 0.05 and absf(p.z - s[1]) < s[3] * 0.5 + 0.05:
						through += 1
						worst = name_id
				if absf(p.z - 3.85) < 0.1 and absf(p.x) > 0.6 and absf(p.x) < 5.3:
					through += 1
					worst = "front wall"
	var day := book.today()
	print("      states seen: ", states.keys(), "  ", day)
	for l in book.log_lines:
		print("        ", l)
	_expect(through == 0, "nobody walks through furniture or walls (%d of %d samples, %s)" % [through, samples, worst])
	_expect(day.sold > 0 and book.money > money, "customers buy: %d pieces, %d coins earned" % [day.sold, book.money - money])
	_expect(day.visits >= 6, "visits are counted: %d" % day.visits)
	var sold: int = day.sold
	g.shop.set_open(false)
	await _go(world.data.settlement.x + 300.0, world.data.settlement.z)
	g.shop.set_open(true)
	for i in 40:
		g.shop.customers.advance(1.0, 0.1, false)
	_expect(book.today().sold > sold, "the coin box sells while the player is away: %d pieces" % (book.today().sold - sold))
	g.shop.set_open(false)


func _cook(kind: String, parts: Dictionary, chop: Array = [], stir := false, turn := false) -> Dictionary:
	var v: KitchenVessel = g.shop.kitchen.vessels[kind]
	for id: String in parts:
		if not Items.has(StringName(id)):
			print("      no such item: ", id)
			continue
		for i in int(parts[id]):
			var s := ItemStack.make(StringName(id), 1, 0.7)
			if id in chop:
				s.prep = &"chop"
				s.prep_quality = 0.9
			if v.accepts(s):
				v.add(s)
	for i in 4000:
		if kind == "bowl":
			v.stir(0.3)
			if i > 30:
				break
			continue
		v.advance(0.1, 1.0)
		if stir and i % 20 == 0:
			v.stir(0.8)
		if turn and v.turned_at < 0.0 and v.t > 0.5:
			v.turn()
		if v.t >= 1.1:
			break
	return g.shop.kitchen.serve(kind)


func _cooking() -> void:
	await _shop_go(-3.0, -2.2)
	var ok := 0
	for r: RecipeDef in Recipes.all().values():
		var parts := {}
		var chop := []
		for p in r.need:
			for id: StringName in Items.all():
				if RecipeDef.fits(p, id):
					parts[String(id)] = parts.get(String(id), 0) + int(p.n)
					if p.get("prep", "") == "chop":
						chop.append(String(id))
					break
		var res := _cook(String(r.vessel), parts, chop, r.stir, r.turn)
		if res.recipe and res.recipe.id == r.id and res.stack.quality > 0.5:
			ok += 1
		else:
			print("      %s from %s gave %s %s" % [r.id, parts, res.stack.id if res.stack else "nothing", res.notes])
	_expect(ok == Recipes.all().size(), "every recipe can be cooked well: %d of %d" % [ok, Recipes.all().size()])
	var junk := _cook("pot", {bone = 1, turnip = 2, egg = 1})
	print("      odd mix: ", junk.stack.id if junk.stack else "nothing", " ", junk.notes)
	# By hand through the real view: chop, then cook.
	g.shop.pantry.add(ItemStack.make(&"carrot", 3, 0.6))
	g.ui.open_station("board")
	await _frames(40)
	var st := g.ui.station as StationView
	var c := st.chopping
	var src: ItemStack = g.shop.pantry.stacks.filter(func(s: ItemStack) -> bool: return s.id == &"carrot" and s.prep == &"")[0]
	c.add(g.shop.pantry.take(src, 2), g.shop.pantry)
	for m: float in c.marks.duplicate():
		c.blade_x = m + 0.003
		c.cut()
	for i in 60:
		await get_tree().process_frame
	_expect(g.shop.pantry.stacks.any(func(s: ItemStack) -> bool: return s.id == &"carrot" and s.prep == &"chop" and s.prep_quality > 0.8), "cutting board turns carrots into clean pieces")
	for k: String in ["bowl", "pot", "pan", "oven"]:
		g.ui.open_station(k)
		await _frames(30)
	g.ui.close()
	await _frames(5)
	_expect(world.player.controls_enabled and get_viewport().get_camera_3d() == world.rig.camera, "leaving the stove gives the camera back")


func _windows() -> void:
	g.collect(ItemStack.make(&"bread", 2, 0.6))
	g.ui.open_pack()
	g.ui.open_transfer(g.shop.storage)
	g.ui.open_shelf(g.shop.fixtures[0])
	g.ui.open_ledger()
	for p: String in ["Prices", "Supplies", "Improvements"]:
		(g.ui.panel as LedgerPanel).page = p
		g.ui.panel.refresh()
	g.ui.open_orders()
	g.ui.open_recipes()
	g.ui.close()
	var m := g.book.money
	g.book.money = 500
	_expect(g.shop.buy_supply(&"flour", 3) and g.book.money < 500, "supplies can be ordered")
	g.shop.deliver()
	_expect(g.shop.delivery.stacks.any(func(s: ItemStack) -> bool: return s.id == &"flour"), "the carrier brings them")
	g.book.money = m


func _save_all() -> void:
	await _shop_go(0.0, 1.0)
	g.shop.kitchen.vessels.pot.add(ItemStack.make(&"turnip", 2, 0.5))
	g.book.set_price(&"bread", 17)
	g.drop_item(&"iron_ore", 2, world.player.global_position)
	await _frames(10)
	var a := JSON.stringify(world.snapshot().gameplay)
	world.save_game(false)
	world.queue_free()
	await _frames(5)
	Session.load_data(SLOT)
	await _open()
	g = world.gameplay
	var b := JSON.stringify(world.snapshot().gameplay)
	var x: Dictionary = JSON.parse_string(a)
	var y: Dictionary = JSON.parse_string(b)
	var diff := PackedStringArray()
	for key: String in x:
		if JSON.stringify(x[key]) != JSON.stringify(y.get(key)):
			diff.append(key)
	print("      differences after loading: ", diff)
	_expect(g.book.price(&"bread") == 17 and g.shop.fixtures[0].slots.any(func(s: ItemStack) -> bool: return s != null), "shelves and prices come back")
	_expect(g.shop.kitchen.vessels.pot.count() == 2, "the pot keeps its contents")
	for key in diff:
		print("        ", key, "\n          ", JSON.stringify(x[key]).left(500), "\n          ", JSON.stringify(y.get(key)).left(500))


## Saves from version 0.1.0 have no goods in them.
func _old_save() -> void:
	var d := world.snapshot()
	d.erase("gameplay")
	SaveManager.write(SLOT, d)
	world.queue_free()
	await _frames(5)
	Session.load_data(SLOT)
	await _open()
	g = world.gameplay
	_expect(g.book.money > 0 and not g.known.is_empty(), "an old save loads and gets the starting goods")
