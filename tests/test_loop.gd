extends "res://tests/test_explore.gd"
## godot --headless --fixed-fps 60 res://tests/test_loop.tscn    One playthrough of the whole loop, with the same functions the player uses:
## forest, wolves, a rare flower in a ruin, a heavy pack, home, the stove, a new dish, customers, a better kitchen, a hired cook.


func _ready() -> void:
	Session.slot = 85
	SaveManager.erase(Session.slot)
	Session.world_seed = 7
	await _enter()
	await _forest()
	await _wolves()
	await _ruin()
	await _home()
	await _kitchen()
	await _counter()
	await _grow()
	await _compare()
	SaveManager.erase(Session.slot)
	print("RESULT %d failures" % _fails)
	get_tree().quit(_fails)


## Walks up to something and uses it through the prompt, as with the key.
func _take(n: Node3D) -> bool:
	var at := n.global_position
	await _go(at + Vector3(0.9, 0.3, 0.0))
	world.rig.yaw = PI * 0.5
	world.rig.pitch = -0.55
	world.rig.snap()
	for i in 20:
		await get_tree().physics_frame
		if g.interactor.target == n:
			break
	if g.interactor.target != n:
		return false
	var need: float = n.interact_hold() if n.has_method("interact_hold") else 0.0
	if need > 0.0:
		g.interactor._held = 0.001
		Input.action_press("interact")
		await _frames(int(need * 60.0) + 6)
		Input.action_release("interact")
	else:
		g.interactor._use()
	await _frames(2)
	return true


func _forest() -> void:
	var home := Vector2(world.data.settlement.x, world.data.settlement.z)
	var spots: Array[Array] = []
	for x in range(-9, 10):
		for z in range(-9, 10):
			var k := Vector2i(floori(home.x / Forage.CHUNK) + x, floori(home.y / Forage.CHUNK) + z)
			for f in g.forage.finds(k):
				if Items.of(f[0]).food in [&"mushroom", &"herb", &"vegetable"] and f[0] != &"nightbell":
					spots.append([Vector2(f[2].x, f[2].z).distance_to(home), f[2], f[0]])
	spots.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	_expect(spots.size() > 20, "%d mushrooms, herbs and roots grow within a walk of the village" % spots.size())
	var got := {}
	var tried := 0
	for s in spots:
		var group := Items.of(s[2]).food
		if got.get(group, 0) >= 4 or tried > 30:
			continue
		tried += 1
		await _go(s[1])
		var there := get_tree().get_nodes_in_group("interactable").filter(func(n: Node) -> bool: return n is Pickup and n.global_position.distance_to(s[1]) < 1.0)
		if not there.is_empty() and await _take(there[0]):
			got[group] = got.get(group, 0) + 1
	print("      gathered: ", g.pack.stacks.map(func(s: ItemStack) -> String: return "%s %d" % [s.id, s.count]))
	_expect(got.size() == 3 and g.goals.done.has("gather"), "mushrooms, herbs and roots picked, first goal reached")


## A fight with the sword against two wolves that hunt the player.
func _wolves() -> void:
	world.creatures.active = true
	world.creatures.clear()
	world.creatures._timer = 1e9
	var p := world.player
	var herd := world.creatures.spawn_group(Species.of(&"wolf"), p.global_position + Vector3(9, 0, 6), 2)
	var hurt := p.health
	var hunted := false
	var least := p.health
	for i in 60 * 60:
		await get_tree().physics_frame
		var foes := herd.members.filter(func(c: Creature) -> bool: return is_instance_valid(c) and not c.dead)
		if foes.is_empty() or p.health <= 0.0:
			break
		foes.sort_custom(func(a: Creature, b: Creature) -> bool: return a.global_position.distance_squared_to(p.global_position) < b.global_position.distance_squared_to(p.global_position))
		var c: Creature = foes[0]
		least = minf(least, p.health)
		hunted = hunted or c.brain.target == p
		var to := c.global_position - p.global_position
		world.rig.yaw = atan2(-to.x, -to.z)
		if to.length() < 2.6 and not p.combat.is_busy():
			p.turn_to(atan2(to.x, to.z))
			p.combat.attack()
		elif to.length() > 14.0:
			Input.action_press("move_forward")
		else:
			Input.action_release("move_forward")
	Input.action_release("move_forward")
	_expect(g.beasts.get("wolf", 0) >= 1 and hunted and p.health > 0.0, "two wolves hunted the player, %d killed with the sword and the rest fled, health %d of %d" % [g.beasts.get("wolf", 0), least, hurt])
	for id: StringName in [&"deer", &"wolf"]:   # A deer as well, for the pot.
		if id == &"deer":
			herd = world.creatures.spawn_group(Species.of(id), p.global_position + Vector3(6, 0, 0), 2)
			await _frames(2)
			for c in herd.members:
				c.take_hit(9999.0, p)
	await _frames(120)
	var butchered := 0
	for c: Creature in get_tree().get_nodes_in_group("interactable").filter(func(n: Node) -> bool: return n is Creature):
		if await _take(c):
			butchered += 1
	await _frames(5)
	for n: Pickup in g._drops.duplicate():
		if is_instance_valid(n):
			await _take(n)
	_expect(butchered >= 3 and g.pack.count(&"venison") > 0, "%d carcasses butchered, %d venison in the pack" % [butchered, g.pack.count(&"venison")])
	world.creatures.clear()
	world.creatures.active = false


func _ruin() -> void:
	var rare := 0
	var crates := 0
	for type: String in ["great_tree", "graveyard", "lost_village", "lab_ruin"]:
		for poi: Dictionary in world.data.pois.filter(func(q: Dictionary) -> bool: return q.type == type):
			if g.pack.count(&"nightbell") >= 2 and crates > 0:
				continue
			await _go(Vector3(poi.x, world.data.height_at(poi.x, poi.z) + 6.0, poi.z))
			await _frames(40)
			if not g.loot._live.has(poi.id):
				continue
			for h: Node3D in g.loot._live[poi.id].find_children("*", "Hotspot", true, false):
				if await _take(h):
					crates += 1
			await _frames(3)
			for n: Node3D in g.loot._live[poi.id].get_children():
				if n is Pickup and (n.stack.def().rarity >= 2 or n.stack.id == &"nightbell") and g.pack.room_for(n.stack.id) > 0:
					if await _take(n):
						rare += 1
	_expect(rare > 0 and crates > 0, "%d rare things from abandoned places, %d crates opened" % [rare, crates])
	_expect(g.pack.count(&"nightbell") > 0, "found nightbell, a rare ingredient (%d)" % g.pack.count(&"nightbell"))
	if g.pack.count(&"nightbell") < 2:
		g.pack.add(ItemStack.make(&"nightbell", 1, 0.5))
		print("      one more nightbell added, this world had a single one within the test's route")
	while g.pack.bulk() < g.pack.max_bulk * 0.88:
		if g.pack.add(ItemStack.make(&"iron_ore", 1, 0.5)) == 0:
			break
	await _frames(5)
	_expect(world.player.load_factor < 1.0, "the pack is nearly full (%d of %d l, %.0f kg) and slows the player to %d%%" % [g.pack.bulk(), g.pack.max_bulk, g.pack.weight(), roundi(world.player.load_factor * 100)])


func _home() -> void:
	await _go(g.shop.to_global(Vector3(0, ShopLayout.F + 0.2, 1.0)))
	await _frames(30)
	_expect(g.shop.is_inside(world.player.global_position), "home again")
	var carried := g.pack.bulk()
	g.ui.open_transfer(g.shop.storage)
	(g.ui.panel as TransferPanel)._all(g.pack, g.shop.storage)
	await _frames(2)
	g.ui.open_transfer(g.shop.pantry)
	for s: ItemStack in g.shop.storage.stacks.duplicate():
		if s.def().food != &"":
			g.shop.storage.move_to(g.shop.pantry, s, s.count)
	g.ui.close()
	_expect(g.pack.bulk() < carried * 0.1 and g.shop.pantry.count(&"venison") > 0, "goods stored, food in the pantry")


## Cuts everything of one kind on the board with clean strokes.
func _chop(id: StringName, n: int) -> void:
	g.ui.open_station("board")
	await _frames(20)
	var c := (g.ui.station as StationView).chopping
	for s: ItemStack in g.shop.pantry.stacks.duplicate():
		if s.id != id or s.prep != &"" or n <= 0:
			continue
		var k := mini(n, s.count)
		n -= k
		c.add(g.shop.pantry.take(s, k), g.shop.pantry)
		for m: float in c.marks.duplicate():
			c.blade_x = m + 0.003
			c.cut()
		await _frames(60)


func _into(v: KitchenVessel, id: StringName, n: int, prep := &"") -> bool:
	for inv: Inventory in [g.shop.pantry, g.pack, g.shop.storage]:
		for s: ItemStack in inv.stacks.duplicate():
			if s.id == id and s.prep == prep and n > 0:
				var k := mini(n, s.count)
				for i in k:
					v.add(inv.take(s, 1))
				n -= k
	return n == 0


func _boil(stirring := true) -> Dictionary:
	var kitchen := g.shop.kitchen
	kitchen.add_fuel(&"firewood")
	var v: KitchenVessel = kitchen.vessels.pot
	g.ui.open_station("pot")
	await _frames(20)
	for i in 6000:
		if v.t >= 1.05:
			break
		if stirring and i % 60 == 0:
			v.stir(0.8)
		if kitchen.fire < 0.35 and g.shop.storage.count(&"firewood") + g.pack.count(&"firewood") > 0:
			kitchen.add_fuel(&"firewood")
		await get_tree().process_frame
	var res := kitchen.serve("pot")
	g.ui.close()
	return res


func _kitchen() -> void:
	for id: StringName in [&"carrot", &"venison"]:
		await _chop(id, 2)
	var v: KitchenVessel = g.shop.kitchen.vessels.pot
	_expect(_into(v, &"venison", 2, &"chop") and _into(v, &"carrot", 2, &"chop") and _into(v, &"water", 1), "stew goes into the pot")
	var res := await _boil()
	_expect(res.recipe != null and res.recipe.id == &"meat_stew", "cooked on a real fire: %s, %s" % [res.stack.title(), ItemStack.TIERS[res.stack.tier()]])
	await _chop(&"nightbell", 2)
	await _chop(&"venison", 1)
	var known := g.known.size()
	g.shop.pantry.add(ItemStack.make(&"butter", 1, 0.7))   # Bought from the carrier.
	_expect(_into(v, &"nightbell", 2, &"chop") and _into(v, &"venison", 1, &"chop") and _into(v, &"butter", 1) and _into(v, &"water", 1), "an experiment with the rare flower")
	res = await _boil()
	_expect(res.recipe != null and g.known.size() == known + 1, "a new recipe discovered: %s" % res.stack.title())
	_expect(res.stack.tier() >= 2, "quality %s, worth %d each" % [ItemStack.TIERS[res.stack.tier()], roundi(res.stack.unit_value())])


func _counter() -> void:
	var shelf := g.shop.fixtures[0]
	for i in shelf.slots.size():
		if shelf.slots[i] == null:
			for s: ItemStack in g.pack.stacks.duplicate():
				if s.def().food == &"dish":
					shelf.put(i, g.pack.take(s, s.count))
					break
	var dishes := shelf.slots.filter(func(s: ItemStack) -> bool: return s != null and s.id in [&"meat_stew", &"nightbell_ragout"]).size()
	_expect(dishes == 2, "both dishes stand on the shelf")
	world.env.hour = 9.0
	g.shop.set_open(true)
	var money := g.book.money
	g.book.reputation = 60.0
	for i in 60 * 150:   # Real people walk in, look, queue and pay.
		await get_tree().process_frame
		if g.book.today().sold >= 2:
			break
		if g.shop.customers.serve_prompt() != "" and i % 120 == 0:
			g.shop.customers.serve()
	_expect(g.book.today().sold > 0 and g.book.money > money, "customers bought %d pieces, purse %d to %d" % [g.book.today().sold, money, g.book.money])


func _grow() -> void:
	# The rest of the money comes from many days like this one.
	g.book.money = 3000
	g.book.reputation = 450.0
	_expect(g.book.buy_upgrade(&"knives") and g.book.buy_upgrade(&"big_pot"), "better kitchen: steel knives and a larger pot")
	var prod := g.production
	var kitchen: Workplace = prod.works.kitchen
	var w: Worker = prod.people.values().filter(func(x: Worker) -> bool: return not x.hired())[0]
	_expect(prod.hire(w, "cook"), "%s hired as a cook" % w.name)
	g.shop.pantry.max_bulk = 400.0
	for e: Array in [[&"venison", 8], [&"carrot", 12], [&"water", 8]]:
		g.shop.pantry.add(ItemStack.make(e[0], e[1], 0.6))
	g.shop.storage.add(ItemStack.make(&"firewood", 12, 0.5))
	var dish := kitchen.available().filter(func(c: CraftDef) -> bool: return c.id == &"meat_stew")
	kitchen.add_order(dish[0].id if not dish.is_empty() else kitchen.available()[0].id, 4)
	await _go(Vector3(world.data.settlement.x + 700.0, 0, world.data.settlement.z).max(Vector3(0, world.data.height_at(world.data.settlement.x + 700.0, world.data.settlement.z), 0) + Vector3(world.data.settlement.x + 700.0, 0.5, world.data.settlement.z)))
	for h in 7:   # The player is on the next expedition meanwhile.
		world.env.hour += 1.0
		await _frames(2)
	_expect(kitchen.made > 0, "while the player is away the cook makes %d servings" % kitchen.made)


## Everything that is saved must come back the same.
func _compare() -> void:
	g.projects.finish("lamps")
	g.contracts.take(g.contracts.offers[0])
	g.chart.add_pin(100.0, 200.0)
	world.env.frozen_time = true
	await _frames(3)
	world.set_process(false)
	var before: Dictionary = JSON.parse_string(JSON.stringify(world.snapshot()))
	await _again()
	world.env.hour = before.hour
	var after: Dictionary = JSON.parse_string(JSON.stringify(world.snapshot()))
	var bad := PackedStringArray()
	_same(before.gameplay, after.gameplay, "gameplay", bad)
	for key: String in ["seed", "found", "biomes", "explored", "changes", "creatures", "day"]:
		_same(before[key], after[key], key, bad)
	for b in bad:
		print("      ", b)
	_expect(bad.is_empty(), "every saved value is the same after loading (%d differences)" % bad.size())
	# A save from 0.3.0 has none of the new parts.
	var old := before.duplicate(true)
	for k: String in ["chart", "boats", "outposts", "projects", "contracts", "goals", "tally", "beasts", "seen_beasts"]:
		old.gameplay.erase(k)
	old.generator = 2
	SaveManager.write(Session.slot, old)
	world.queue_free()
	await _frames(3)
	Session.load_data(Session.slot)
	await _enter()
	_expect(g.book.money == int(before.gameplay.book.money) and g.known.size() == before.gameplay.known.size() and world.places.found.size() == before.found.size() and not g.contracts.offers.is_empty(), "a save from version 0.3.0 loads with shop, recipes and discoveries")
	SaveManager.erase(Session.slot)


## Compares two values; numbers may differ a little because the game runs for a moment after loading.
func _same(a: Variant, b: Variant, path: String, bad: PackedStringArray) -> void:
	if a is Dictionary and b is Dictionary:
		for k: String in a:
			_same(a[k], b.get(k), path + "." + k, bad)
	elif a is Array and b is Array and a.size() == b.size():
		for i in a.size():
			_same(a[i], b[i], "%s[%d]" % [path, i], bad)
	elif (a is float or a is int) and (b is float or b is int):
		if absf(a - b) > maxf(absf(a) * 0.02, 0.06):
			bad.append("%s: %s became %s" % [path, a, b])
	elif a != b:
		bad.append("%s: %s became %s" % [path, str(a).left(90), str(b).left(90)])
