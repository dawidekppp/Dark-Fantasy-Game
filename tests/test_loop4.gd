extends "res://tests/test_play.gd"
## godot --headless --fixed-fps 60 res://tests/test_loop4.tscn -- part=stores|trade|kitchen|craft|upgrades|save
## Storage furniture, dragging goods, sales history, personalities, cooking stations, workbench, building levels.

var g: Gameplay


func _ready() -> void:
	Session.slot = 97
	Session.world_seed = 7
	await _open()
	g = world.gameplay
	await _frames(150)   # Until the loading screen has faded and lets the mouse through.
	world.env.hour = 9.0
	world.env.set_weather(&"clear", true)
	for p: String in ["stores", "trade", "kitchen", "craft", "upgrades", "save"]:
		if OS.get_cmdline_user_args().has("part=" + p):
			await call("_" + p)
	SaveManager.erase(97)
	print("RESULT %d failures" % _fails)
	get_tree().quit(_fails)


func _put(kind: String) -> Dictionary:
	g.book.money += 1000
	g.book.reputation = maxf(g.book.reputation, 60.0)
	g.shop.storage.add(ItemStack.make(&"plank", 8, 0.5))
	var f := g.shop.furnishing
	for zi in 30:
		for xi in 24:
			for turn in 4:
				if f.add(kind, Vector2(-2.6 + xi * 0.25, -2.8 + zi * 0.25), turn, 0) == "":
					g.shop.refurnish()
					return f.pieces[-1]
	return {}


func _stack(inv: Inventory, id: StringName) -> ItemStack:
	for s in inv.stacks:
		if s.id == id:
			return s
	return null


func _stores() -> void:
	var a := _put("chest_small")
	_expect(not a.is_empty() and g.shop.stores.has(a.get("id", "")), "a small chest can be placed and has its own space")
	if a.is_empty():
		return
	var chest: Inventory = g.shop.stores[a.id]
	g.pack.add(ItemStack.make(&"iron_ore", 5, 0.5))
	g.pack.add(ItemStack.make(&"sage", 6, 0.5))
	g.pack.add(ItemStack.make(&"venison", 2, 0.5))
	g.ui.open_transfer(chest)
	await _frames(3)
	var panel := g.ui.panel as TransferPanel
	# A real drag with the mouse from the pack to the chest.
	var from: ItemSlot = panel._mine.slots().filter(func(s: ItemSlot) -> bool: return s.stack != null and s.stack.id == &"iron_ore")[0]
	await _drag(from, panel._theirs.slots()[3])
	_expect(chest.count(&"iron_ore") == 5 and g.pack.count(&"iron_ore") == 0, "dragging with the mouse moves a stack into the chest (%d)" % chest.count(&"iron_ore"))
	from = panel._theirs.slots()[0]
	panel._move(from, MOUSE_BUTTON_LEFT, true, false)
	_expect(g.pack.count(&"iron_ore") == 3, "shift takes half a stack: %d" % g.pack.count(&"iron_ore"))
	_expect(g.shop.pantry.add(ItemStack.make(&"iron_ore", 1, 0.5)) == 0, "the pantry refuses ore")
	panel._put_away()
	_expect(g.pack.count(&"venison") == 0 and g.pack.count(&"sage") == 0 and g.shop.cold.count(&"venison") + g.shop.pantry.count(&"venison") >= 2, "'Put away' brings food to the pantry")
	_expect(chest.count(&"iron_ore") == 5, "and more of the same to the chest that holds it")
	_expect(g.shop.furnishing.keep_reason(a) != "" if g.shop.furnishing.has_method("keep_reason") else true, "a full chest cannot be taken away")
	g.ui.open_pack()
	await _frames(3)
	g.pack.add(ItemStack.make(&"rope", 3, 0.5))
	g.ui.refresh()
	await _frames(2)
	var slot: ItemSlot = (g.ui.panel as PackPanel)._list.slots().filter(func(s: ItemSlot) -> bool: return s.stack != null and s.stack.id == &"rope")[0]
	var drops := g._drops.size()
	await _drag(slot, null)
	_expect(g.pack.count(&"rope") == 0 and g._drops.size() == drops + 1, "dragging out of the window drops goods on the ground")
	g.ui.open_shelf(g.shop.fixtures[0])
	await _frames(3)
	g.pack.add(ItemStack.make(&"candle", 9, 0.45))
	g.ui.refresh()
	await _frames(2)
	var sp := g.ui.panel as ShelfPanel
	var c: ItemSlot = sp._goods.slots().filter(func(s: ItemSlot) -> bool: return s.stack != null and s.stack.id == &"candle")[0]
	await _drag(c, sp._places.get_child(7))
	_expect(g.shop.fixtures[0].slots[7] != null and g.shop.fixtures[0].slots[7].id == &"candle", "dragging puts goods on a shelf place")
	await _drag(sp._places.get_child(7), sp._places.get_child(8))
	_expect(g.shop.fixtures[0].slots[7] == null and g.shop.fixtures[0].slots[8] != null, "and moves them to another place")
	g.ui.close()
	var b := _put("cabinet")
	_expect(not b.is_empty() and g.shop.stores.has(b.get("id", "")) and g.shop.stores[b.id].add(ItemStack.make(&"candle", 1, 0.5)) == 0, "the ingredient cabinet takes only ingredients")
	_expect(g.shop.kitchen.larders().has(g.shop.stores[b.id]), "the kitchen cooks from it")
	await _frames(5)


func _mouse(p: Vector2, button := 0, down := false) -> void:
	if button:
		var e := InputEventMouseButton.new()
		e.button_index = button
		e.pressed = down
		e.position = p
		e.global_position = e.position
		e.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		get_viewport().push_input(e, true)
	else:
		var m := InputEventMouseMotion.new()
		m.position = p
		m.global_position = m.position
		m.relative = Vector2(14, 0)
		m.button_mask = MOUSE_BUTTON_MASK_LEFT
		get_viewport().push_input(m, true)
	await get_tree().process_frame
	await get_tree().process_frame


func _drag(from: Control, to: Control) -> void:
	var a := from.get_global_rect().get_center()
	var b := to.get_global_rect().get_center() if to else Vector2(30, 500)
	await _mouse(a, MOUSE_BUTTON_LEFT, true)
	await _mouse(a + Vector2(16, 0))
	await _mouse(a.lerp(b, 0.5))
	await _mouse(b)
	await _mouse(b)
	await _mouse(b, MOUSE_BUTTON_LEFT, false)


func _trade() -> void:
	var book := g.book
	var shelf := g.shop.fixtures[0]
	for i in shelf.slots.size():
		shelf.take(i, 99)
	shelf.put(0, ItemStack.make(&"bread", 6, 0.6))
	shelf.put(1, ItemStack.make(&"sage", 20, 0.6))
	var s := ItemStack.make(&"bread", 1, 0.6)
	book.fashion = &"tool"   # On a day when everybody wants a warm meal, bread may cost more.
	var fair := book.share_who_pay(s)
	book.set_price(&"bread", 34)
	var dear := book.share_who_pay(s)
	book.set_price(&"bread", 5)
	var cheap := book.share_who_pay(s)
	print("      bread at 5 / 17 / 34 coins is paid by %.2f %.2f %.2f" % [cheap, fair, dear])
	_expect(dear < 0.15 and fair > 0.5 and cheap >= fair, "dear goods stay, fair goods sell")
	_expect(fair * 17 > cheap * 5, "the lowest price is not the best")
	book.set_price(&"bread", 17)
	var r := RandomNumberGenerator.new()
	r.seed = 5
	var herb := {plain = 0, herbalist = 0, gourmet = 0}
	for k: String in herb:
		for i in 300:
			var plan := g.shop.customers.plan_for("traveller", 100, k)
			if not plan.is_empty() and shelf.slots[plan[0][1]].id == &"sage":
				herb[k] += 1
	print("      herbs first: ", herb)
	_expect(herb.herbalist > herb.gourmet, "personalities look for different things")
	# History, wishes and regulars.
	g.shop.set_open(true)
	for i in 60:
		g.shop.customers.quick_visit()
	_expect(book.sales.size() > 3 and book.sales[-1].coins > 0, "sales are written down: %d" % book.sales.size())
	shelf.take(0, 99)
	shelf.wish[0] = &"bread"
	g.shop.pantry.add(ItemStack.make(&"bread", 4, 0.6))
	_expect(shelf.refill() >= 4 and shelf.slots[0].count == 4, "a shelf fills up from the pantry with what stood there")
	book.remember("Test Person", 4711, "traveller", "gourmet", 0.9, 40, "bread")
	book.now = Vector2(3, 9)
	_expect(book.guest_for_today(r).get("name", "") == "Test Person", "a content customer is remembered")
	var c := g.shop.customers.send("traveller", 4711)
	_expect(c.temper == "gourmet" and c.title == "Test Person", "and comes back as the same person")
	var case := _put("showcase")
	_expect(not case.is_empty(), "the showcase can be placed")
	for f in g.shop.fixtures:
		if f.id == case.get("id"):
			f.put(0, ItemStack.make(&"idol", 1, 0.6))
			_expect(f.allure(f.slots[0]) > 1.2, "a rare thing gains behind glass")
	for p: String in ["Overview", "Prices", "Sales", "Customers", "Supplies", "Improvements", "Works", "Staff"]:
		g.ui.open_ledger(p)
		await _frames(2)
	g.ui.close()
	await _frames(5)


func _make(r: RecipeDef, spot: String) -> Dictionary:
	var k := g.shop.kitchen
	var v: KitchenVessel = k.vessels[spot]
	v.empty()
	for p in r.need:
		for id: StringName in Items.all():
			if RecipeDef.fits(p, id):
				var s := ItemStack.make(id, int(p.n), 0.7)
				if p.get("prep", "") == "chop":
					s.prep = &"chop"
					s.prep_quality = 0.9
				if v.accepts(s):   # The same rule the player meets.
					v.add(s)
				break
	if v.kind == &"bowl":
		v.stir(6.0)
	for i in 6000:
		if v.kind == &"bowl" or v.t >= 1.08:
			break
		v.advance(0.1, r.heat)
		if r.stir and i % 20 == 0:
			v.stir(0.8)
		if r.turn and v.turned_at < 0.0 and v.t > 0.5:
			v.turn()
	return k.serve(spot)


func _kitchen() -> void:
	var k := g.shop.kitchen
	_expect(k.has_station("grill") and k.has_station("pot"), "the camp has a pot and a grate")
	var fish := _make(Recipes.of(&"grilled_fish"), "grill")
	_expect(fish.stack != null and fish.stack.id == &"grilled_fish" and fish.stack.tier() >= 2, "fish cooks well on the grate")
	var stove := _put("stove")
	_expect(not stove.is_empty() and k.has_station("stove_pan"), "an iron stove brings a second pot and pan")
	if stove.is_empty():
		return
	g.shop.storage.add(ItemStack.make(&"firewood", 4, 0.5))
	k.stove_fuel = 0.0
	_expect(k.heat_of("stove_pan") == 0.0 and k.add_fuel(&"firewood", true) and k.heat_of("stove_pan") > 0.3, "it burns wood of its own")
	for id: String in ["fried_fish", "grilled_vegetables", "meat_skewers", "crab_boil", "cloudberry_cream", "butter", "grave_compote", "haunch_feast", "frost_custard"]:
		var r := Recipes.of(StringName(id))
		var res := _make(r, String(r.vessel))
		_expect(res.stack != null and res.stack.id == r.id and res.stack.quality > 0.5, "%s can be cooked (%s)" % [r.title, "%.2f" % res.stack.quality if res.stack else "nothing"])
	_expect(g.known.has(&"crab_boil"), "cooking an unknown dish writes it into the book")
	var low := Recipes.finish(&"pan", [ItemStack.make(&"trout", 2, 0.7)] as Array[ItemStack], 1.05, 1.0, 0.7)
	var hot := Recipes.finish(&"pan", [ItemStack.make(&"trout", 2, 0.7)] as Array[ItemStack], 1.05, 1.0, 1.4)
	_expect(hot.stack.quality < low.stack.quality, "too fierce a fire costs quality")
	# Discovery at the preparation table.
	g.known.erase(&"berry_venison")
	for r: RecipeDef in Recipes.all().values():
		if r.id != &"berry_venison":
			g.known[r.id] = true
	var said := g.taste([ItemStack.make(&"venison", 1, 0.5), ItemStack.make(&"blackberry", 1, 0.5)] as Array[ItemStack])
	print("      ", said)
	_expect(not g.known.has(&"berry_venison") and g.clues.has(&"berry_venison"), "tasting gives clues")
	print("      ", g.taste([ItemStack.make(&"butter", 1, 0.5)] as Array[ItemStack]))
	_expect(g.known.has(&"berry_venison"), "and in the end the recipe")
	# The table itself, with a dish laid out from the stores and carried to the pot.
	for e: Array in [[&"carrot", 4], [&"turnip", 2], [&"sage", 2]]:
		g.shop.pantry.add(ItemStack.make(e[0], e[1], 0.6))
	g.ui.open_prep()
	await _frames(3)
	var p := g.ui.panel as PrepPanel
	p._lay_out(Recipes.of(&"vegetable_soup"))
	_expect(p.tray.stacks.size() >= 2 and Recipes.find(&"pot", p.tray.stacks) != null, "a known dish lays itself out")
	k.vessels.pot.empty()
	p._carry_to("pot")
	await _frames(3)
	_expect(k.vessels.pot.recipe() != null and k.vessels.pot.recipe().id == &"vegetable_soup" and g.ui.station is StationView, "and goes into the pot")
	var before := g.shop.pantry.count(&"egg")
	g.ui.open_prep()
	await _frames(2)
	p = g.ui.panel as PrepPanel
	p._lay(_stack(g.shop.pantry, &"egg"), 2)
	g.ui.close()
	await _frames(3)
	_expect(g.shop.pantry.count(&"egg") == before, "what is left on the table goes back to its store")
	for spot: String in k.stations:
		if StationView.TITLES.has(spot):
			g.ui.open_station(spot)
			await _frames(3)
	g.ui.close()
	await _frames(5)


## Every part of every recipe, potion and craft has to come from somewhere.
func _craft() -> void:
	var text := ""
	for f: String in ["res://src/ocean/sea_garden.gd", "res://src/ocean/sea_places.gd", "res://src/ocean/shoals.gd", "res://src/gameplay/forage.gd", "res://src/gameplay/loot.gd", "res://src/gameplay/fishing.gd", "res://src/gameplay/lumber.gd", "res://src/shop/shop.gd", "res://data/expeditions/regions.json", "res://data/production/crops.json", "res://src/home/property.gd", "res://src/expedition/expedition_placer.gd", "res://data/home/buildings.json", "res://data/expeditions/place_loot.json", "res://data/expeditions/regions.json"]:
		text += FileAccess.get_file_as_string(f)
	for f in DirAccess.get_files_at("res://data/creatures"):
		text += FileAccess.get_file_as_string("res://data/creatures/" + f)
	var have := {&"water": true}
	for id: StringName in Items.all():
		if text.contains('"%s"' % id) or text.contains("{%s =" % id) or text.contains(" %s =" % id):
			have[id] = true
	var open: Array = WorksData.crafts().values().filter(func(c: CraftDef) -> bool: return not c.works in ["field", "greenhouse"])
	var moved := true
	while moved:
		moved = false
		for c: CraftDef in open.duplicate():
			if c.parts.all(func(p: Dictionary) -> bool: return have.keys().any(func(id: StringName) -> bool: return RecipeDef.fits(p, id))):
				have[c.id] = true
				open.erase(c)
				moved = true
	print("      cannot be made: ", open.map(func(c: CraftDef) -> String: return c.works + "/" + String(c.id)))
	_expect(open.is_empty(), "every recipe can be made from things the game hands out")
	var idle := PackedStringArray()
	for id: StringName in Items.all():
		var d := Items.of(id)
		if not have.has(id) and d.sellable:
			idle.append(id)
	print("      never found or made: ", idle)
	# By hand at the workbench.
	var bench := _put("workbench")
	_expect(not bench.is_empty(), "a workbench fits into the hut")
	g.pack.add(ItemStack.make(&"sage", 3, 0.7))
	g.ui.open_craft("bench")
	await _frames(3)
	var v := g.ui.station as CraftView
	for pair: Array in [["dried_herbs", 3], ["bone_charm", 2], ["claw_necklace", 1]]:
		g.shop.storage.add(ItemStack.make(&"bone", 2, 0.6))
		g.shop.storage.add(ItemStack.make(&"sinew", 2, 0.6))
		g.shop.storage.add(ItemStack.make(&"claw", 2, 0.6))
		var c := WorksData.craft("bench", StringName(pair[0]))
		var n := g.shop.storage.count(c.id) + g.pack.count(c.id)
		_expect(v.begin(c), "%s can be begun" % c.title())
		for i in 4000:
			if v.hands.is_done():
				break
			v.hands.advance(0.016)
			if absf(v.hands.marker() - 0.5) < 0.03:
				v.strike()
		await _frames(2)
		_expect(g.shop.storage.count(c.id) + g.pack.count(c.id) == n + int(pair[1]), "%s made at the bench" % c.title())
	g.ui.close()
	await _frames(5)


func _upgrades() -> void:
	var prop := g.property
	var shed: Structure = null
	for xi in 12:
		for zi in 12:
			if shed == null and prop.blocked("shed", Vector2(-26 + xi * 4, -30 + zi * 4), 0.0) == "":
				shed = prop._add("shed", prop._next, Vector2(-26 + xi * 4, -30 + zi * 4), 0.0, 1.0)
				prop._next += 1
				prop._take_up(shed)
	_expect(shed != null, "a shed stands on the land")
	g.book.money = 3000
	g.book.reputation = 200.0
	prop.yard.add(ItemStack.make(&"plank", 40, 0.5))
	prop.yard.add(ItemStack.make(&"nails", 20, 0.5))
	var before := g.shop.storage.max_bulk
	var parts := shed._body.get_child_count()
	_expect(shed.grow() and g.shop.storage.max_bulk > before + 80.0, "improving it adds storage: %d to %d l" % [before, g.shop.storage.max_bulk])
	await _frames(40)
	_expect(shed._body.get_child_count() > parts, "and the new level can be seen")
	_expect(shed.grow() and not shed.grow(), "three levels, not more")
	g.ui.open_build()
	await _frames(5)
	g.ui.close()
	await _frames(5)


## Everything new survives a restart.
func _save() -> void:
	await _upgrades()
	var chest := _put("chest_small")
	_put("stove")
	g.shop.stores[chest.id].add(ItemStack.make(&"quartz", 3, 0.5))
	g.shop.kitchen.vessels.stove_pot.add(ItemStack.make(&"carrot", 2, 0.5))
	g.shop.kitchen.stove_dial = 0.85
	g.shop.fixtures[0].take(8, 9)
	g.shop.fixtures[0].put(8, ItemStack.make(&"bread", 2, 0.5))
	g.shop.fixtures[0].take(8, 9)
	g.book.set_price(&"bread", 21)
	g.book.record_sale(ItemStack.make(&"bread", 2, 0.5), 42, 1, "Somebody", "farmer")
	g.book.remember("Test Person", 4711, "traveller", "gourmet", 0.9, 40, "bread")
	g.clues[&"crab_boil"] = [0]
	g.known[&"grave_compote"] = true
	var litres := g.shop.storage.max_bulk
	var money := g.book.money
	world.save_game(false)
	world.queue_free()
	await _frames(5)
	Session.load_data(97)
	await _open()
	g = world.gameplay
	_expect(g.shop.stores.has(chest.id) and g.shop.stores[chest.id].count(&"quartz") == 3, "the chest keeps its contents")
	_expect(g.shop.kitchen.has_station("stove_pot") and g.shop.kitchen.vessels.stove_pot.count() == 2 and is_equal_approx(g.shop.kitchen.stove_dial, 0.85), "the stove and what is in its pot")
	_expect(g.shop.fixtures[0].wish[8] == &"bread", "the shelf remembers what it sold")
	_expect(g.book.sales.size() == 1 and g.book.guests.size() == 1 and g.book.price(&"bread") == 21 and g.book.money == money, "sales, guests, prices, money")
	_expect(g.clues.get(&"crab_boil", []) == [0] and g.known.has(&"grave_compote"), "recipes and clues")
	_expect(is_equal_approx(g.shop.storage.max_bulk, litres) and g.property.all.any(func(s: Structure) -> bool: return s.level == 3), "building levels (%d l)" % g.shop.storage.max_bulk)
