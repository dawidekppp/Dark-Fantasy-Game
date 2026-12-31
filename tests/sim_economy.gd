extends "res://tests/test_play.gd"
## godot --headless --fixed-fps 60 res://tests/sim_economy.tscn -- [days=40] [seed=1] [skill=0.6] [mark=1.0]
## Plays the business for many days in a few seconds: trips are counted from the tables of the regions, everything that is
## sold goes over the real shelves, prices and customers. Prints when the player can afford what.

const GOALS: Array[String] = ["f:shelf", "u:storage_2", "b:room_north", "f:shelf", "b:alchemy", "b:sawmill", "u:handcart", "b:shop_house", "f:showcase", "f:shelf", "u:knives", "b:workshop", "f:stove", "b:smithy", "u:pack_2", "u:big_pot", "b:shop_tall", "f:shelf", "f:showcase", "b:tavern", "b:townhouse", "u:pack_3", "b:carriage_house", "b:windmill", "g:carriage_house", "b:map_house", "b:founder", "b:chapel", "g:map_house", "g:carriage_house", "b:high_lantern", "g:map_house"]
const FORAGE := {temperate = {yarrow = 7, sage = 5, thyme = 4, blackberry = 8, wild_garlic = 5, chanterelle = 4, greycap = 4, log = 4, branch = 6}, coast = {sea_fennel = 6, mussels = 8, driftwood = 4, seashell = 4, cod = 4},
	ancient = {fenroot = 2, morel = 6, gravecurrant = 5, moonpetal = 1, log = 3}, swamp = {fenroot = 5, bogcap = 6, reed_bundle = 5, clay = 6}, dark = {gravecurrant = 6, greycap = 6, nightbell = 1, bone = 3, log = 3},
	mountain = {iron_ore = 5, copper_ore = 3, sage = 4, quartz = 2}, frozen = {frostmint = 6, cloudberry = 6, bone = 3}, wasteland = {emberroot = 3, sulphur = 4, iron_ore = 3, bone = 3},
	plains = {sunthread = 3, grain = 6, flax = 4, yarrow = 4, honeycomb = 1}, jungle = {redpaw = 5, pepper = 5, ghost_orchid = 1, resin = 4}, peaks = {snow_lotus = 1, gold_nugget = 1, coal = 4, frost_crystal = 2, silver_ore = 2},
	deep = {kelp = 8, seashell = 5, mussels = 6, red_coral = 2, sea_sponge = 2}}
const DIVES := {coast = 2, deep = 4}        ## Places on the sea floor visited in one trip.

var g: Gameplay
var bag: Dictionary[StringName, int] = {}
var rng := RandomNumberGenerator.new()
var works: Array[String] = ["bench", "kitchen"]
var skill := 0.6
var spent_on := {}
var bought := {}
var grown := {}


func _arg(k: String, d: float) -> float:
	for a in OS.get_cmdline_user_args():
		if a.begins_with(k + "="):
			return float(a.split("=")[1])
	return d


func _ready() -> void:
	Session.slot = 96
	Session.world_seed = 7
	await _open()
	g = world.gameplay
	rng.seed = int(_arg("seed", 1))
	g.shop.customers.rng.seed = rng.seed
	skill = _arg("skill", 0.6)
	var mark := _arg("mark", 1.0)
	var book := g.book
	for s: Inventory in g.shop.all_stores():
		for x: ItemStack in s.stacks.duplicate():
			_give(x.id, x.count)
	print("start %d coins, bag worth %d" % [book.money, _worth()])
	var goal := 0
	for day in range(1, int(_arg("days", 40)) + 1):
		book.now = Vector2(day, 9)
		book.new_day(day, rng)
		var out := day % 2 == 1
		var where := ""
		if out:
			where = _trip()
		_make(2 if out else 5)
		_stock(mark)
		var visits := int(780.0 / g.shop.customers.interval() / (1.7 if out else 1.0) + rng.randf())
		for v in visits:
			g.shop.customers.quick_visit()
			if v == visits / 2 and not out:
				_stock(mark)
		for o: Dictionary in book.orders.duplicate():
			if _has(StringName(o.item)) >= int(o.n):
				_give(StringName(o.item), -int(o.n))
				book.orders.erase(o)
				book.money += int(o.coins)
				book.today().income += int(o.coins)
				book.add_reputation(o.rep)
		while goal < GOALS.size() and _buy(GOALS[goal]):
			print("      day %d bought %s, %d left" % [day, GOALS[goal], book.money])
			goal += 1
		var t := book.today()
		if day % 4 < 2:
			print("%2d %-14s visits %2d buyers %2d sold %2d income %4d  money %5d  rep %4d rank %d  kinds %2d bag %5d" % [day, where, t.visits, t.buyers, t.sold, t.income, book.money, book.reputation, book.rank(), g.shop.stock_kinds(), _worth()])
	var tops := book.sold.keys()
	tops.sort_custom(func(a: StringName, b: StringName) -> bool: return book.sold[a].income > book.sold[b].income)
	print("best sellers: ", ", ".join(tops.slice(0, 14).map(func(id: StringName) -> String: return "%s %dx %d" % [id, book.sold[id].n, book.sold[id].income])))
	var by := {}
	for id in book.sold:
		var c := String(Items.of(id).food if Items.of(id).food in [&"dish", &"drink"] else Items.of(id).category)
		by[c] = int(by.get(c, 0)) + int(book.sold[id].income)
	print("income by kind: ", by, "   turned: ", book.turned)
	print("spent on provisions: ", spent_on)
	print("next goal: ", GOALS[goal] if goal < GOALS.size() else "all done")
	SaveManager.erase(96)
	get_tree().quit()


func _has(id: StringName) -> int:
	return bag.get(id, 0)


func _give(id: StringName, n: int) -> void:
	bag[id] = maxi(_has(id) + n, 0)
	if bag[id] == 0:
		bag.erase(id)


func _worth() -> int:
	var v := 0.0
	for id in bag:
		v += Items.of(id).value * bag[id]
	return int(v)


## A sensible player goes to the best land that is open and that they dare to enter.
func _trip() -> String:
	var j := g.journeys
	var best := "temperate"
	var tier := 1
	var top := 0.0
	for k: String in Regions.all():
		if j.locked(k) != "":
			continue
		for d in range(1, j.depth(k) + 1):
			var risk := Regions.danger(k, d)
			if risk > 1 + g.book.rank() + j.trips / 4 or ExpeditionBook.cost(k, d) > g.book.money / 3:
				continue
			var score := risk + rng.randf() * 1.6
			if score > top:
				top = score
				best = k
				tier = d
	var place := j.offer(best, tier, 7)
	g.book.spend(ExpeditionBook.cost(best, tier))
	for id: String in ["wagon", "guide", "healer", "tracker"]:   # Bought when it does not hurt.
		var price := ExpeditionBook.provision_cost(id, Regions.danger(best, tier))
		if price * 12 < g.book.money:
			g.book.spend(price)
			spent_on[id] = int(spent_on.get(id, 0)) + price
			place[id] = true
	j.left_for(place)
	var def := Regions.of(best)
	var haul: Array = []
	for i in 3 + tier:   # Rich spots found on the way.
		var d: Array = def.deposits[rng.randi() % def.deposits.size()]
		haul.append([StringName(d[1]), rng.randi_range(d[2][0], d[2][1]) * (int(d[3]) + tier - 1)])
	for k: String in FORAGE[best]:
		haul.append([StringName(k), rng.randi_range(0, FORAGE[best][k])])
	for i in 2:
		for b in Regions.beasts(best).slice(0, 5):
			if rng.randf() < 0.35:
				for id: StringName in b.drops:
					if rng.randf() < b.drops[id].z:
						haul.append([id, rng.randi_range(int(b.drops[id].x), int(b.drops[id].y))])
	var spots: Array = def.places.keys().filter(func(k: String) -> bool: return Loot.PLACES.has(k) and Loot.PLACES[k][0] > 0)
	var loot := Loot.new()
	loot.luck = 0.04 * (tier - 1)
	loot.wealth = Loot.wealth_of(Regions.danger(best, tier))
	loot.treasures = def.rare
	var visit: Array = [spots[rng.randi() % spots.size()], spots[rng.randi() % spots.size()]]
	if rng.randf() < 0.5:
		visit.append(def.heart[rng.randi() % def.heart.size()])
	for k: String in visit:
		var t: Array = Loot.PLACES.get(k, Loot.ANYWHERE)
		for i in int(t[0] * 0.7) + int(t[1]) * 3:
			var s: ItemStack = loot._roll(t, rng, 0.22)
			haul.append([s.id, s.count])
	for i in int(DIVES.get(best, 0)):
		var kinds := SeaPlaces.LOOT.keys()
		var l: Array = SeaPlaces.LOOT[kinds[rng.randi() % kinds.size()]]
		for k in int(int(l[1]) * 0.7) + int(l[2]) * 3:
			var s: ItemStack = loot._roll([0, 0, l[3], l[4]], rng, 0.22)
			haul.append([s.id, s.count])
		if rng.randf() < 0.5:   # A pearl bed.
			haul.append([&"pearl", rng.randi_range(1, 4)])
	loot.free()
	if DIVES.has(best):
		for id: StringName in [&"redfin", &"shark", &"ray", &"eel", &"seal", &"whale"]:
			if id != &"redfin" and rng.randf() < 0.25:
				_drops(id, haul, 1.0)
		if rng.randf() < [0.0, 0.06, 0.1][tier - 1] * 0.4:   # Met, and won.
			_drops(&"kraken" if rng.randf() < 0.5 else &"megalodon", haul, 1.0)
	else:
		var gi := Giants.all()
		if rng.randf() < float(gi.huge[tier - 1]):
			var kind := Giants._draw(rng, best, false, "")
			if kind != "":
				for id: String in gi.kinds[kind].shed:   # Half of what lies on its round is found, one in four is brought down.
					haul.append([StringName(id), ceili(int(gi.kinds[kind].shed[id]) * 0.5)])
				if rng.randf() < 0.25 and g.book.rank() >= 2:
					_drops(StringName(kind), haul, 1.0)
		if rng.randf() < float(gi.legendary[tier - 1]) * 0.35:
			var kind := Giants._draw(rng, best, true, "")
			if kind != "":
				_drops(StringName(kind), haul, 1.0)
	haul.sort_custom(func(a: Array, b: Array) -> bool: return Items.of(a[0]).value / Items.of(a[0]).bulk > Items.of(b[0]).value / Items.of(b[0]).bulk)
	var room := g.pack.max_bulk + ExpeditionRun.HOLD + (140.0 if place.has("wagon") else 0.0) + 90.0 * int(grown.get("carriage_house", 0)) + (260.0 if g.book.has(&"handcart") else 0.0)
	var v := 0.0
	for e: Array in haul:
		var n := mini(int(e[1]), int(room / Items.of(e[0]).bulk))
		room -= n * Items.of(e[0]).bulk
		_give(e[0], n)
		v += n * Items.of(e[0]).value
	if j.trips < 2:
		haul.sort_custom(func(a: Array, b: Array) -> bool: return Items.of(a[0]).value * a[1] > Items.of(b[0]).value * b[1])
		print("      haul: ", ", ".join(haul.slice(0, 12).map(func(e: Array) -> String: return "%s x%d" % [e[0], e[1]])))
	j.came_back(place, int(v), false)
	return "%s %d (%d)" % [best.left(6), tier, v]


func _drops(kind: StringName, haul: Array, share: float) -> void:
	var d := Species.of(kind).drops
	for id: StringName in d:
		if rng.randf() < d[id].z * share:
			haul.append([id, rng.randi_range(int(d[id].x), int(d[id].y))])


## Works through the most rewarding recipes and crafts that the goods at home allow.
func _make(rounds: int) -> void:
	for id: StringName in [&"grain", &"flour", &"salt", &"egg", &"milk", &"spirit", &"tallow"]:
		if _has(id) < 6 and Shop.SUPPLIES.has(String(id)) and g.book.money > 40:
			var cost := g.shop.supply_price(id) * 6
			g.book.spend(cost)
			_give(id, 6)
	for r in rounds:
		var best := {}
		var gain := 3.0
		for d: RecipeDef in Recipes.all().values():
			if not d.known and g.journeys.trips < 3 + int(Items.of(d.id).rarity) * 4:
				continue
			var use := _parts(d.need)
			if use.is_empty():
				continue
			_try_gain(d.id, d.makes, use, best, gain)
			gain = maxf(gain, best.get("gain", 0.0))
		for c: CraftDef in WorksData.crafts().values():
			if not c.works in works:
				continue
			var use := _parts(c.parts)
			if not use.is_empty():
				_try_gain(c.id, c.makes, use, best, gain)
				gain = maxf(gain, best.get("gain", 0.0))
		if best.is_empty():
			return
		for id: StringName in best.use:
			_give(id, -best.use[id])
		_give(best.id, best.n)


func _try_gain(id: StringName, n: int, use: Dictionary, best: Dictionary, over: float) -> void:
	var cost := 0.0
	for k: StringName in use:
		cost += Items.of(k).value * use[k]
	var v := (Items.of(id).value * n - cost) * (1.0 if _has(id) < 5 else 0.2)
	if v > over:
		best.merge({id = id, n = n, use = use, gain = v}, true)


func _parts(need: Array) -> Dictionary:
	var use := {}
	for p: Dictionary in need:
		var left := int(p.n)
		var ids := bag.keys().filter(func(id: StringName) -> bool: return RecipeDef.fits(p, id))
		ids.sort_custom(func(a: StringName, b: StringName) -> bool: return Items.of(a).value < Items.of(b).value)
		for id: StringName in ids:
			var k := mini(_has(id) - int(use.get(id, 0)), left)
			if k > 0:
				use[id] = int(use.get(id, 0)) + k
				left -= k
		if left > 0:
			return {}
	return use


## Fills the real shelves, the most valuable first, all kinds different.
func _stock(mark: float) -> void:
	var ids := bag.keys().filter(func(id: StringName) -> bool: return Items.of(id).sellable and Items.of(id).value > 3.0 and not g.shop.stocks(id) and not id in [&"log", &"plank", &"clay", &"nails"])
	ids.sort_custom(func(a: StringName, b: StringName) -> bool: return _pull(a) > _pull(b))
	for f in g.shop.fixtures:
		for i in f.slots.size():
			var id: StringName = f.slots[i].id if f.slots[i] else (ids.pop_front() if not ids.is_empty() else &"")
			if id == &"" or _has(id) == 0:
				continue
			g.book.prices[id] = maxi(roundi(Items.of(id).value * mark), 1)
			var made := Items.of(id).food in [&"dish", &"drink"] or Items.of(id).category in [&"medicine", &"tool", &"trade"]
			_give(id, -f.put(i, ItemStack.make(id, _has(id), skill if made else 0.5)))


func _pull(id: StringName) -> float:
	var d := Items.of(id)
	var w := 0.0
	for k: String in CustomerTypes.all():
		if CustomerTypes.all()[k].rank <= g.book.rank():
			w += CustomerTypes.desire(k, d) * CustomerTypes.all()[k].share * clampf(inverse_lerp(CustomerTypes.all()[k].purse[1] * 1.05, CustomerTypes.all()[k].purse[0] * 0.8, d.value), 0.0, 1.0)
	return w * sqrt(d.value)


func _buy(what: String) -> bool:
	var book := g.book
	var kind := what.split(":")[1]
	match what[0]:
		"u":
			return book.money - 40 >= ShopBook.UPGRADES[kind].cost and book.buy_upgrade(StringName(kind))
		"f":
			var c: int = Furnishing.kinds()[kind].coins
			if book.money - 40 < c or book.rank() < int(Furnishing.kinds()[kind].get("rank", 0)):
				return false
			for id: String in Furnishing.kinds()[kind].get("goods", {}):
				g.shop.storage.add(ItemStack.make(StringName(id), int(Furnishing.kinds()[kind].goods[id]), 0.5))
			for zi in 30:
				for xi in 24:
					for turn in 4:
						if g.shop.furnishing.add(kind, Vector2(-2.6 + xi * 0.25, -2.8 + zi * 0.25), turn, 0) == "":
							g.shop.refurnish()
							return true
			return true
		"b":
			var d: Dictionary = g.property.catalogue()[kind]
			if book.money - 40 < int(d.coins) or book.rank() < int(d.get("rank", 0)):
				return false
			var short := 0.0
			for id: String in d.goods:   # What the bag lacks comes from the carrier at half more than its worth.
				short += maxf(int(d.goods[id]) - _has(StringName(id)), 0) * Items.of(StringName(id)).value * 1.5
			if book.money - 40 < int(d.coins) + short:
				return false
			book.spend(int(d.coins) + int(short))
			for id: String in d.goods:
				_give(StringName(id), -int(d.goods[id]))
			if d.has("shop"):
				book.tier = int(d.shop)
				g.shop.rebuild()
			elif d.has("room"):
				g.shop.furnishing.add_room(d.room)
				g.shop.refurnish()
			else:
				works.append(kind)
				if kind in ["carriage_house", "map_house"]:
					grown[kind] = 1
			return true
		"g":   # One level more.
			var cost := int(float(g.property.catalogue()[kind].coins) * (0.8 if grown[kind] == 1 else 1.9))
			if book.money - 40 < cost or book.rank() < mini(int(g.property.catalogue()[kind].rank) + grown[kind] - 1, 4):
				return false
			book.spend(cost)
			grown[kind] += 1
			return true
	return false
