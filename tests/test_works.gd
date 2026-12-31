extends "res://tests/test_play.gd"
## godot --headless --fixed-fps 60 res://tests/test_works.tscn -- part=rules|hands|staff|save
## Alchemy, workplaces, garden beds, hired people and their saves in the real scene.

var g: Gameplay
var prod: Production


func _ready() -> void:
	var part := "rules"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("part="):
			part = a.trim_prefix("part=")
	Session.slot = SLOT if part == "save" else {rules = 91, hands = 92, staff = 93}[part]
	SaveManager.erase(Session.slot)
	Session.world_seed = 7
	await _open()
	_bind()
	world.env.hour = 9.0
	world.env.set_weather(&"clear", true)
	g.book.money = 5000
	g.book.reputation = 900.0
	await call("_" + part)
	SaveManager.erase(Session.slot)
	print("RESULT %d failures" % _fails)
	get_tree().quit(_fails)


func _everything() -> Dictionary:
	var d := g.carried_to_dict()
	d.merge(g.home_to_dict())
	return d


func _bind() -> void:
	g = world.gameplay
	prod = g.production


func _own(id: String, level := 1) -> Workplace:
	var p := prod.works[id]
	if not p.owned:   # Raise its building somewhere on the land.
		var prop := g.property
		prop.land = 2
		for k: String in Property.catalogue():
			if Property.catalogue()[k].get("works", "") == id:
				for i in 400:
					var at := Vector2.from_angle(i * 2.4) * (14.0 + i * 0.1) + Property.CENTRE
					if prop.blocked(k, at, 0.0) == "":
						var s := prop._add(k, prop._next, at, 0.0, 0.0)
						prop._next += 1
						s.hammer(999.0)
						break
				break
	p.owned = true
	p.set_level(level)
	return p


func _worker(trade: String, n := 0) -> Worker:
	while g.property.beds() < 14:
		g.property.land = 2
		for i in 400:
			var at := Vector2.from_angle(i * 2.4) * (14.0 + i * 0.1) + Property.CENTRE
			if g.property.blocked("cottage_a", at, 0.0) == "":
				var s := g.property._add("cottage_a", g.property._next, at, 0.0, 0.0)
				g.property._next += 1
				s.hammer(999.0)
				break
	for i in n:
		prod.meet("farmer")
	var w := prod.meet("carpenter")
	_expect(prod.hire(w, trade), "%s can be hired as %s" % [w.name, trade])
	return w


## Lets hours pass like sleeping does.
func _pass(hours: float) -> void:
	var left := hours
	while left > 0.0:
		var h := minf(left, 1.0)
		world.env.hour += h
		if world.env.hour >= 24.0:
			world.env.hour -= 24.0
			world.env.day += 1
		await get_tree().process_frame
		await get_tree().process_frame
		left -= h


# ---------------------------------------------------------------- rules

func _rules() -> void:
	for c: CraftDef in WorksData.crafts().values():
		for p in c.parts:
			for a: String in p.any:
				_expect_quiet(a.begins_with("#") or Items.has(StringName(a)), "%s needs unknown item %s" % [c.id, a])
		_expect_quiet(Items.has(c.id), "%s is no item" % c.id)
	for r in Alchemy.reagents():
		_expect_quiet(Items.has(r), "reagent %s is no item" % r)
	for p: PotionDef in Alchemy.potions().values():   # The usual mixture works for every potion, well ground and at the right heat.
		var f := Flask.new()
		f.pour_base(ItemStack.make(p.base, 1, 0.5))
		for k: StringName in p.usual:
			var s := ItemStack.make(k, p.usual[k], 0.5)
			s.prep = &"grind"
			s.prep_quality = 0.95
			f.add(s)
		_expect_quiet(f.potion() == p, "%s does not form from its usual parts (%s)" % [p.id, f.essence])
		f.fuel = 500.0
		var mid := (p.band.x + p.band.y) * 0.5
		f.fire = mid
		for i in 400:
			if f.heat < mid and f.fire < mid + 0.1:
				f.bellows(0.25)
			elif f.heat > mid + 0.03:
				f.damper(0.25)
			f.advance(0.25)
			if f.t > 1.05:
				break
		var res := f.pour_off(1)
		_expect(res.potion == p and res.stack.quality > 0.5, "%s: %s in %s, quality %.2f" % [p.title(), Alchemy.describe(p.aim * p.power), p.base, res.stack.quality if res.stack else 0.0])
	var bad := Flask.new()
	bad.pour_base(ItemStack.make(&"water", 1, 0.5))
	bad.add(ItemStack.make(&"sage", 2, 0.5))
	bad.add(ItemStack.make(&"venom_gland", 1, 0.5))
	_expect(bad.pour_off(1).stack.id == &"murky_mixture", "a wrong mixture turns murky")
	# Raising a crop: watered beds ripen, dry ones wait.
	var wet := GardenBed.new()
	var dry := GardenBed.new()
	var carrot := WorksData.craft("field", &"carrot")
	for b: GardenBed in [wet, dry]:
		b.sow(&"carrot", 0.5)
	for i in 30:
		wet.water = 1.0
		wet.advance(0.05, carrot.work, false)
		dry.advance(0.05, carrot.work, false)
	_expect(wet.is_ripe() and not dry.is_ripe(), "watered beds ripen in %.1f days, dry ones do not" % carrot.work)
	_expect(wet.harvest(carrot, 0, 0.5).count > dry.harvest(carrot, 0, 0.5).count, "and give more")
	# Money: what an average hand adds in a day of eight hours, against wage and upkeep.
	print("      daily gain of an average worker at plain quality, before wages:")
	for c: CraftDef in WorksData.crafts().values():
		if c.works in ["kitchen", "field", "greenhouse"]:
			continue
		var cost := 0.0
		for p in c.parts:
			var least := INF
			for a: String in p.any:
				if not a.begins_with("#"):
					least = minf(least, Items.of(StringName(a)).value)
			cost += least * p.n if least < INF else 5.0 * p.n
		var gain: float = Items.of(c.id).value * c.makes - cost
		var trade: Dictionary = WorksData.trades().get(WorksData.works()[c.works].get("trade", ""), {pay = 0})   # The workbench in the shop has no hired hand.
		print("        %-10s %-18s %5.0f a round, %5.0f a day, wage about %d" % [c.works, c.id, gain, gain * 480.0 * 0.85 / c.work, trade.pay])
		_expect_quiet(gain > 0.0, "%s loses money" % c.id)


func _expect_quiet(ok: bool, what: String) -> void:
	if not ok:
		_expect(false, what)


# ---------------------------------------------------------------- by hand

func _hands() -> void:
	var mill := prod.works.mill
	_expect(not mill.owned and _own(mill.id).owned, "the mill can be used once it is built")
	g.ui.open_works("smithy")
	g.ui.open_works("mill")
	g.ui.open_works("kitchen")
	for id: String in ["mill", "sawmill", "tannery", "weaver", "workshop", "smithy"]:
		var p := _own(id, 3)
		p.input.add(ItemStack.make(&"firewood", 2, 0.5))
		var c := p.available()[0]
		for part in c.parts:
			g.pack.add(ItemStack.make(StringName(part.any[0]), part.n, 0.6))
		g.ui.open_craft(id)
		await _frames(5)
		var v := g.ui.station as CraftView
		_expect(v.begin(c), "%s: work on %s begins" % [p.def.title, c.title().to_lower()])
		var t := 0.0
		var h := v.hands
		while h and not h.is_done() and t < 120.0:   # A careful player.
			t += 1.0 / 60.0
			match h.mode:
				"drag": h.move(1.5 / 60.0, 1.0 / 60.0)
				"turn": h.move(0.8 / 60.0, 1.0 / 60.0)
				"beat":
					if (h.side > 0.0 and h.marker() > 0.93) or (h.side < 0.0 and h.marker() < 0.07):
						v.strike()
				_:
					if h.mode == "forge" and h.heat < 0.6:
						h.reheat(0.05)
					elif absf(h.marker() - 0.5) < 0.05:
						v.strike()
			await get_tree().process_frame
		await _frames(3)
		_expect(p.output.count(c.id) == c.makes, "  %d x %s on the rack after %.0f s, quality %.2f" % [p.output.count(c.id), c.title(), t, p.output.stacks[-1].quality if not p.output.stacks.is_empty() else 0.0])
	# Leaving early gives the material back.
	g.pack.add(ItemStack.make(&"log", 1, 0.6))
	g.ui.open_craft("sawmill")
	(g.ui.station as CraftView).begin(WorksData.craft("sawmill", &"plank"))
	_expect(g.pack.count(&"log") == 0, "work takes the material")
	g.ui.close()
	await _frames(3)
	_expect(prod.works.sawmill.input.count(&"log") == 1, "and gives it back when left unfinished")
	# The alchemist's bench.
	var lab := _own("alchemy", 1)
	for e: Array in [[&"yarrow", 3], [&"tallow", 1], [&"firewood", 1]]:
		lab.input.add(ItemStack.make(e[0], e[1], 0.6))
	g.ui.open_lab()
	await _frames(5)
	var a := g.ui.station as AlchemyView
	for i in 3:
		a.mortar = ItemStack.make(&"yarrow", i + 1, 0.6)
	lab.input.remove_id(&"yarrow", 3)
	for i in 300:
		a.grind(0.05)
	a.tip()
	a.pour(&"tallow")
	a.stoke(&"firewood")
	var f := g.alchemy.flask
	_expect(f.potion() != null and f.potion().id == &"salve", "yarrow in tallow turns towards salve")
	var waited := 0
	while f.t < 1.05 and waited < 9000:
		if f.heat < 0.30 and f.fire < 0.4:
			f.bellows(1.0 / 60.0)
		waited += 1
		await get_tree().process_frame
	a.bottle()
	_expect(lab.output.count(&"salve") >= 2, "%d salves after %.0f s, quality %.2f" % [lab.output.count(&"salve"), waited / 60.0, lab.output.stacks[0].quality if not lab.output.stacks.is_empty() else 0.0])
	g.ui.open_journal()
	(g.ui.panel as JournalPanel).page = "Reagents"
	g.ui.panel.refresh()
	g.ui.close()
	# Potions and venom on the player.
	var pl := world.player
	pl.health = 60.0
	g.tonics.poison(1.6)
	await _frames(120)
	_expect(pl.health < 58.5, "venom hurts (%.1f)" % pl.health)
	g.pack.add(ItemStack.make(&"antidote", 1, 0.6))
	g.use_item(g.pack.stacks.filter(func(s: ItemStack) -> bool: return s.id == &"antidote")[0])
	_expect(not g.tonics.has(&"venom") and g.tonics.has(&"warded"), "the antidote ends it")
	g.tonics.drink(ItemStack.make(&"stoneskin_draught", 1, 0.5))
	await _frames(3)
	pl.health = 100.0
	pl.take_hit(20.0, pl.global_position + Vector3.RIGHT, "test")
	_expect(absf(pl.health - 90.0) < 1.0, "stoneskin halves a blow (%.0f left)" % pl.health)
	# Beds by hand.
	_own("field")
	g.pack.add(ItemStack.make(&"carrot", 1, 0.6))
	g.sites.choice["field"] = &"carrot"
	g.sites._bed_action(prod.works.field, 0)
	g.sites._bed_action(prod.works.field, 0)
	var bed := prod.works.field.beds[0]
	_expect(bed.crop == &"carrot" and bed.water > 0.9, "a bed is sown and watered")
	bed.t = 1.0
	g.sites._bed_action(prod.works.field, 0)
	_expect(g.pack.count(&"carrot") >= 5 and bed.crop == &"", "and harvested, %d carrots" % g.pack.count(&"carrot"))


# ---------------------------------------------------------------- hired people

## The whole chain far from the player's eyes, then the same people with bodies.
func _staff() -> void:
	g.book.tier = 1   # The hut has too little room for the stores of so many workplaces.
	g.shop.rebuild()
	await _go(world.data.settlement.x + 260.0, world.data.settlement.z + 10.0)
	world.player.set_physics_process(false)
	var store := g.shop.storage
	store.max_bulk = 2000.0
	for id: String in ["sawmill", "workshop", "mill", "field", "smithy", "alchemy"]:
		_own(id)
	store.add(ItemStack.make(&"log", 8, 0.5))
	store.add(ItemStack.make(&"grain", 20, 0.5))
	store.add(ItemStack.make(&"nails", 6, 0.5))
	store.add(ItemStack.make(&"iron_ore", 8, 0.5))
	store.add(ItemStack.make(&"coal", 10, 0.5))
	prod.works.sawmill.add_order(&"plank", -1)
	prod.works.workshop.add_order(&"oak_stool", 3)
	prod.works.mill.add_order(&"flour", 2)
	prod.works.field.add_order(&"grain", -1)
	prod.works.smithy.add_order(&"nails", -1)
	prod.works.smithy.add_order(&"iron_ingot", 2)
	prod.works.kitchen.add_order(&"bread", -1)
	var known: Dictionary = g.known.duplicate()
	print("      known dishes: ", known.keys())
	var dish: StringName = known.keys()[0]
	prod.works.kitchen.queue.clear()
	prod.works.kitchen.add_order(dish, -1)
	for p in WorksData.craft("kitchen", dish).parts:
		var id: String = p.any[0]
		if id.begins_with("#"):
			id = String(Items.all().values().filter(func(d: ItemDef) -> bool: return d.food == StringName(id.substr(1)))[0].id)
		g.shop.pantry.add(ItemStack.make(StringName(id), p.n * 3, 0.5))
	store.add(ItemStack.make(&"firewood", 10, 0.5))
	_expect(prod.hire_problem(prod.meet("farmer"), "weaver") != "", "nobody can be hired for a place that is not built")
	var team := {}
	var n := 0
	for t: String in ["sawyer", "carpenter", "miller", "farmer", "smith", "cook", "carrier", "carrier", "gatherer", "cashier"]:
		team[t + str(n)] = _worker(t)
		n += 1
	var money := g.book.money
	await _pass(9.0)
	print("      after one day: ", store.stacks.map(func(s: ItemStack) -> String: return "%s %d" % [s.id, s.count]))
	for w in prod.staff():
		print("        %-22s %-9s %3d pieces  %s" % [w.name, w.trade, w.pieces, w.note])
	_expect(prod.works.sawmill.made > 0, "the sawyer cut %d planks from carried logs" % prod.works.sawmill.made)
	_expect(prod.works.mill.made > 0 and prod.works.mill.queue.is_empty(), "the miller finished the order: %d flour" % prod.works.mill.made)
	_expect(prod.works.smithy.made > 2, "the smith smelted and forged %d pieces" % prod.works.smithy.made)
	_expect(prod.works.kitchen.made > 0, "the cook made %d x %s" % [prod.works.kitchen.made, dish])
	_expect(prod.works.field.beds.any(func(b: GardenBed) -> bool: return b.crop == &"grain" and b.water > 0.0), "the farmer sowed and watered")
	_expect(team.gatherer8.pieces > 0 and store.count(&"log") + prod.works.sawmill.input.count(&"log") > 0, "the gatherer brought timber")
	await _pass(24.0)
	_expect(g.book.money < money, "wages and upkeep were paid (%d a day)" % (prod.wages() + prod.upkeep()))
	await _pass(24.0)
	_expect(prod.works.workshop.made > 0, "the carpenter built %d stools from those planks" % prod.works.workshop.made)
	_expect(g.shop.fixtures.any(func(f: ShelfFixture) -> bool: return f.slots.any(func(s: ItemStack) -> bool: return s != null and s.id in [&"oak_stool", &"flour", &"firewood"])), "the shopkeeper put new goods on the shelves")
	_expect(prod.works.field.made > 0, "the farmer harvested %d grain" % prod.works.field.made)
	# Near the player: people walk to their work.
	world.env.hour = 9.0
	g.shop.set_door(false)
	store.max_bulk += 300.0   # The day before has filled it, and a full storeroom leaves carriers idle.
	store.add(ItemStack.make(&"log", 8, 0.5))
	prod.works.sawmill.output.add(ItemStack.make(&"plank", 12, 0.5))   # Something is always waiting to be fetched.
	world.player.set_physics_process(true)
	await _go(g.shop.to_global(Vector3(0, 0, 9)).x, g.shop.to_global(Vector3(0, 0, 9)).z)
	for i in 1200:
		await get_tree().process_frame
		if world.townsfolk.residents.size() > 0 and i > 60:
			break
	_expect(world.townsfolk.active and world.townsfolk.nav.baked, "the yard is awake")
	print("      storeroom %d of %d l, sawmill rack %d l" % [store.bulk(), store.max_bulk, prod.works.sawmill.output.bulk()])
	var before := {}
	for w in prod.staff():
		before[w] = w.pieces
	var worst := {}
	for i in 60 * 100:
		await get_tree().process_frame
		if i % 60 == 0:
			for w in prod.staff():
				if w.body() and w.resident.arrived:
					var far := w.body().global_position.distance_to(prod.post_of(w).pos)
					if prod.post_of(w).key == w.resident.spot.get("key", ""):
						worst[w] = maxf(worst.get(w, 0.0), far)
	for w in prod.staff():
		print("        %-22s %-9s +%d pieces, worst distance %.1f, arrived %s  %s" % [w.name, w.trade, w.pieces - before[w], worst.get(w, -1.0), w.resident.arrived, w.note])
		if w.trade in ["sawyer", "cook", "cashier", "smith"]:
			_expect(worst.get(w, 99.0) < 1.6, "%s reaches the workplace (%.1f m)" % [w.trade, worst.get(w, 99.0)])
	_expect(prod.staff().any(func(w: Worker) -> bool: return w.trade == "carrier" and w.pieces > before[w]), "a carrier moved goods on foot")
	prod.dismiss(team.cook5)
	_expect(not team.cook5.hired() and prod.crew_of("kitchen").is_empty(), "people can be let go")
	g.book.money = 0
	prod.morning(world.env.day + 1)
	prod.morning(world.env.day + 2)
	_expect(prod.staff().is_empty(), "without wages they leave after two days")
	_expect(not prod.works.sawmill.paid, "and places without upkeep stay closed")
	g.ui.open_hire(prod.people.values()[0])
	g.ui.open_ledger("Works")
	g.ui.open_ledger("Staff", "cook")
	g.ui.close()


# ---------------------------------------------------------------- saves

func _save() -> void:
	var saw := _own("sawmill", 2)
	saw.input.add(ItemStack.make(&"log", 2, 0.5))
	saw.add_order(&"plank", 7)
	saw.fuel = 0.5
	_own("field").beds[2].sow(&"flax", 0.6)
	prod.works.field.beds[2].t = 0.4
	var w := _worker("sawyer")
	var c := _worker("carrier")
	c.act = prod.haulage._trip("storage", "in:sawmill", ["log"], 2)
	c.act.phase = "bring"
	c.goods.add(ItemStack.make(&"log", 1, 0.5))
	w.act = {craft = "plank", t = 0.5, q = 0.4}
	g.alchemy.learn(&"antidote", true)
	g.alchemy.flask.pour_base(ItemStack.make(&"spirit", 1, 0.5))
	g.alchemy.flask.add(ItemStack.make(&"yarrow", 2, 0.5))
	g.tonics.drink(ItemStack.make(&"night_drops", 1, 0.5))
	world.env.frozen_time = true
	var a := JSON.stringify(_everything())
	world.save_game(false)
	world.queue_free()
	await _frames(5)
	Session.load_data(SLOT)
	await _open()
	_bind()
	var x: Dictionary = JSON.parse_string(a)
	var y: Dictionary = JSON.parse_string(JSON.stringify(_everything()))
	for key: String in ["production", "alchemy"]:
		for part: String in x[key]:
			if JSON.stringify(x[key][part]) != JSON.stringify(y[key][part]):
				print("      differs: ", key, ".", part, "\n        ", JSON.stringify(x[key][part]).left(700), "\n        ", JSON.stringify(y[key][part]).left(700))
	_expect(prod.works.sawmill.owned and prod.works.sawmill.level == 2 and prod.works.sawmill.queue[0].left == 7, "leases, levels and orders come back")
	_expect(prod.works.field.beds[2].crop == &"flax", "beds come back")
	_expect(prod.staff().size() == 2 and prod.people[w.id].trade == "sawyer" and prod.people[c.id].goods.count(&"log") == 1, "staff and the load on their shoulders come back")
	_expect(g.alchemy.known.has(&"antidote") and g.alchemy.flask.solids.get(&"yarrow", 0) == 2, "the journal and the flask come back")
	_expect(g.tonics.has(&"night_eyes"), "effects come back")
