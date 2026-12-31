class_name ShopBook
extends RefCounted
## The business behind the counter: money, prices, demand, reputation, upgrades, orders and sales figures. No nodes.

signal changed
signal ranked_up(rank: int)

const RANKS: Array[String] = ["Unknown stall", "Wayside shop", "Trusted shop", "Known house", "Renowned house"]
const RANK_AT: Array[float] = [0.0, 40.0, 150.0, 380.0, 750.0]
const UPGRADES := {
	pack_2 = {title = "Frame pack", cost = 220, rank = 0, text = "Raises pack space from 60 to 95 litres and eases the load."},
	pack_3 = {title = "Mule harness pack", cost = 640, rank = 2, needs = "pack_2", text = "Raises pack space to 140 litres and eases the load further."},
	handcart = {title = "Handcart", cost = 380, rank = 1, text = "Holds 260 litres. Pull it along behind you, but not up steep ground."},
	storage_2 = {title = "Shelves up to the roof", cost = 160, rank = 0, text = "250 more litres in the storeroom."},
	knives = {title = "Good steel knives", cost = 180, rank = 0, text = "Cuts forgive small mistakes, so prepared food gets better."},
	big_pot = {title = "Larger stockpot", cost = 300, rank = 1, text = "Every pot dish gives one more serving."},
	fittings = {title = "Lamps and fittings", cost = 240, rank = 1, text = "A brighter shop. Customers stay longer and leave happier."},
}

var money := 60
var reputation := 0.0
var tier := 0                                    ## Size of the shop building: hut, house, house with an upper floor.
var is_open := false
var prices: Dictionary[StringName, int] = {}
var demand: Dictionary[StringName, float] = {}   ## 1 = normal. Falls when people have had its fill.
var upgrades: Dictionary[StringName, bool] = {}
var days: Array[Dictionary] = []                 ## Newest last: {day, income, sold, visits, buyers, turned, spent}
var sold: Dictionary[StringName, Dictionary] = {}  ## id -> {n, income}
var orders: Array[Dictionary] = []               ## {id, name, type, item, n, tier, until, coins, rep}
var next_order := 1
var log_lines: Array[String] = []
var sales: Array[Dictionary] = []                ## Newest last: {d, h, who, type, id, n, coins, tip, q}
var guests: Array[Dictionary] = []               ## People who liked it here: {name, seed, type, temper, visits, spent, mood, last, likes}
var asked: Dictionary[StringName, int] = {}      ## What people looked for and did not find, by food group or category.
var turned: Dictionary[String, int] = {}         ## Why people left something on the shelf.
var now := Vector2(1, 8)                         ## Day and hour, set by the shop.
var fashion: StringName = &"dish"                ## Food group or category everybody asks for today.


func rank() -> int:
	var r := 0
	for i in RANK_AT.size():
		if reputation >= RANK_AT[i]:
			r = i
	return r


func rank_progress() -> float:
	var r := rank()
	return 1.0 if r == RANKS.size() - 1 else inverse_lerp(RANK_AT[r], RANK_AT[r + 1], reputation)


func add_reputation(v: float) -> void:
	var before := rank()
	reputation = clampf(reputation + v, 0.0, 1000.0)
	if rank() > before:
		ranked_up.emit(rank())
	changed.emit()


func has(up: StringName) -> bool:
	return upgrades.has(up)


func can_buy(up: StringName) -> bool:
	var u: Dictionary = UPGRADES[up]
	return not has(up) and money >= u.cost and rank() >= u.rank and tier >= int(u.get("tier", 0)) and (not u.has("needs") or has(StringName(u.needs)))


func buy_upgrade(up: StringName) -> bool:
	if not can_buy(up):
		return false
	spend(UPGRADES[up].cost)
	upgrades[up] = true
	changed.emit()
	return true


func spend(n: int) -> void:
	money -= n
	today().spent += n
	changed.emit()


func today() -> Dictionary:
	if days.is_empty():
		days.append(_blank(1))
	return days[-1]


static func _blank(day: int) -> Dictionary:
	return {day = day, income = 0, sold = 0, visits = 0, buyers = 0, turned = 0, spent = 0}


func usual_price(id: StringName) -> int:
	return maxi(roundi(Items.of(id).value), 1)


func price(id: StringName) -> int:
	return prices.get(id, usual_price(id))


func set_price(id: StringName, p: int) -> void:
	prices[id] = clampi(p, 1, 9999)
	changed.emit()


## What one piece of this stack costs the customer. Quality and freshness adjust the price tag.
func asking(s: ItemStack) -> int:
	return maxi(roundi(price(s.id) * ItemStack.TIER_VALUE[s.tier()] * s.freshness_factor()), 1)


func demand_of(id: StringName) -> float:
	var d := Items.of(id)
	var f := 1.3 if fashion in [d.food, d.category] else 1.0
	return demand.get(id, 1.0) * f


## Chance that a customer who wants this accepts the price. ratio 1 = fair.
func acceptance(s: ItemStack, type: String, temper := "", allure := 1.0) -> float:
	var t: Dictionary = CustomerTypes.all()[type]
	var ratio := asking(s) / maxf(s.unit_value() * demand_of(s.id) * allure, 0.5)
	var tol: float = (t.tolerance + rank() * 0.05) * float(CustomerTypes.temper(temper).tolerance)
	return 1.0 - smoothstep(tol * 0.88, tol * 1.45, ratio)


## How much a customer wants this stack right now, 0 = not at all.
func appeal(s: ItemStack, type: String, temper := "") -> float:
	var w := CustomerTypes.desire(type, s.def(), temper)
	if w <= 0.0 or s.fresh <= 0.12:
		return 0.0
	var taste: float = CustomerTypes.all()[type].taste + float(CustomerTypes.temper(temper).taste)
	return w * smoothstep(taste - 0.35, taste + 0.25, s.quality) * demand_of(s.id)


## Of all who would like to have this, the share that pays the price on it. Weighted by who comes to a shop like this.
func share_who_pay(s: ItemStack, allure := 1.0) -> float:
	var sum := 0.0
	var all := 0.0
	for k: String in CustomerTypes.all():
		var t: Dictionary = CustomerTypes.all()[k]
		if t.rank > rank():
			continue
		for m: String in CustomerTypes.tempers():
			var w := appeal(s, k, m) * float(t.share) * float(CustomerTypes.temper(m).share)
			var purse := CustomerTypes.purse_of(k, m)
			var can := clampf(inverse_lerp(purse.x, purse.y, float(asking(s))), 0.0, 1.0)
			sum += w * acceptance(s, k, m, allure) * (1.0 - can)
			all += w
	return sum / all if all > 0.0 else 0.0


## Somebody who left in a good mood is remembered and may come back.
func remember(who: String, seed_: int, type: String, temper: String, mood: float, spent: int, likes: String) -> void:
	for g in guests:
		if int(g.seed) == seed_:
			g.visits += 1
			g.spent += spent
			g.mood = lerpf(g.mood, mood, 0.5)
			g.last = int(now.x)
			if likes != "":
				g.likes = likes
			if g.mood < 0.35:
				guests.erase(g)
				note("%s will not come back." % who)
			return
	if mood > 0.62 and spent > 0:
		guests.append({name = who, seed = seed_, type = type, temper = temper, visits = 1, spent = spent, mood = mood, last = int(now.x), likes = likes})
		if guests.size() > 24:
			guests.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.last > b.last)
			guests.resize(24)


## A known face who has not been here today, or an empty dictionary.
func guest_for_today(rng: RandomNumberGenerator) -> Dictionary:
	var free := guests.filter(func(g: Dictionary) -> bool: return int(g.last) < int(now.x))
	return {} if free.is_empty() else free[rng.randi() % free.size()]


func record_sale(s: ItemStack, coins: int, tip := 0, who := "", type := "") -> void:
	sales.append({d = int(now.x), h = snappedf(now.y, 0.1), who = who, type = type, id = String(s.id), n = s.count, coins = coins, tip = tip, q = s.tier()})
	if sales.size() > 240:
		sales.pop_front()
	money += coins + tip
	var d := today()
	d.income += coins + tip
	d.sold += s.count
	var e: Dictionary = sold.get(s.id, {n = 0, income = 0})
	e.n += s.count
	e.income += coins
	sold[s.id] = e
	# Dear goods saturate faster than bread.
	var step := clampf(0.02 + s.def().value / 2200.0, 0.02, 0.2) * s.count
	demand[s.id] = maxf(demand.get(s.id, 1.0) - step, 0.4)
	changed.emit()


## Result of one visit. mood 0..1
func record_visit(mood: float, bought: bool) -> void:
	var d := today()
	d.visits += 1
	if bought:
		d.buyers += 1
	else:
		d.turned += 1
	add_reputation(lerpf(-1.6, 2.4, mood) if bought else lerpf(-1.0, 0.1, mood))


func note(text: String) -> void:
	log_lines.append(text)
	if log_lines.size() > 40:
		log_lines.pop_front()


func new_day(day: int, rng: RandomNumberGenerator) -> void:
	today()
	if days[-1].day < day:
		days.append(_blank(day))
	if days.size() > 30:
		days.pop_front()
	for id: StringName in demand:
		demand[id] = move_toward(demand[id], 1.0, 0.09)
	for k: StringName in asked.keys():   # Old wishes fade.
		asked[k] = int(asked[k] * 0.7)
		if asked[k] == 0:
			asked.erase(k)
	for k: String in turned.keys():
		turned[k] = int(turned[k] * 0.7)
	var groups: Array[StringName] = [&"dish", &"dish", &"herb", &"medicine", &"material", &"mineral", &"animal", &"tool", &"trade", &"mushroom", &"berry"]
	fashion = groups[rng.randi() % groups.size()]
	for o: Dictionary in orders.duplicate():
		if o.until < day:
			orders.erase(o)
			add_reputation(-6.0)
			note("%s waited for %s in vain." % [o.name, Items.of(StringName(o.item)).title.to_lower()])
	if orders.size() < 1 + rank() and rng.randf() < 0.65:
		orders.append(_make_order(day, rng))


func _make_order(day: int, rng: RandomNumberGenerator) -> Dictionary:
	var pool: Array[StringName] = [&"meat_stew", &"mushroom_soup", &"bread", &"grilled_fish", &"roast_meat", &"herbal_tea", &"yarrow", &"morel", &"hide", &"iron_ore", &"resin", &"blackberry", &"plank", &"nails", &"linen", &"candle", &"salve", &"horseshoe", &"wooden_bowl", &"stamina_potion", &"grilled_vegetables", &"meat_skewers", &"reed_basket", &"clay_jug", &"bandage"]
	if rank() >= 1:
		pool.append_array([&"berry_pie", &"meat_pie", &"fish_chowder", &"fenroot", &"copper_ore", &"honeycomb", &"wolf_pelt", &"healing_potion", &"antidote", &"leather_boots", &"oak_stool", &"linen_tunic", &"iron_ingot", &"fried_fish", &"crab_boil", &"berry_preserves", &"fever_draught", &"quartz_pendant", &"redpaw", &"truffle_eggs", &"sunthread_loaf", &"redpaw_tart", &"amber_pendant"] as Array[StringName])
	if rank() >= 2:
		pool.append_array([&"berry_venison", &"honey_cake", &"ember_roast", &"moonpetal", &"silver_ore", &"idol", &"stoneskin_draught", &"sleeping_draught", &"short_sword", &"fur_cloak", &"copper_pot", &"keepsake_chest", &"cloudberry_cream", &"grave_compote", &"ember_draught", &"claw_necklace", &"truffle", &"jungle_curry", &"amber_tonic", &"gold_ring", &"fossil_plaque", &"trail_boots", &"ironwood_shield"] as Array[StringName])
	if rank() >= 3:
		pool.append_array([&"moonpetal_broth", &"nightbell_ragout", &"nightbell", &"frost_crystal", &"rune_tablet", &"night_drops", &"grave_perfume", &"frost_ink", &"fang_blade", &"chitin_mail", &"hoar_cloak", &"haunch_feast", &"frost_custard", &"eye_lantern", &"lotus_tea", &"veil_draught", &"starlight", &"star_blade", &"star_lantern", &"sunthread_robe", &"royal_box"] as Array[StringName])
	var item := pool[rng.randi() % pool.size()]
	var def := Items.of(item)
	var n := clampi(roundi(90.0 / def.value * rng.randf_range(0.6, 1.3)), 1, 8)
	var tier := (1 + (1 if rng.randf() < 0.35 + rank() * 0.1 else 0)) if def.food in [&"dish", &"drink"] or def.category in [&"medicine", &"trade", &"tool"] else 0
	var o := {id = next_order, name = CustomerTypes.random_name(rng), item = String(item), n = n, tier = tier, until = day + rng.randi_range(3, 6),
		coins = roundi(def.value * n * ItemStack.TIER_VALUE[maxi(tier, 1)] * rng.randf_range(1.45, 1.8)), rep = 8.0 + 3.0 * tier + rank() * 2.0}
	next_order += 1
	return o


func order_ready(o: Dictionary, inv: Inventory) -> bool:
	return _order_stacks(o, inv).reduce(func(a: int, s: ItemStack) -> int: return a + s.count, 0) >= int(o.n)


func _order_stacks(o: Dictionary, inv: Inventory) -> Array:
	var l := inv.stacks.filter(func(s: ItemStack) -> bool: return String(s.id) == o.item and s.prep == &"" and s.tier() >= int(o.tier) and s.fresh > 0.3)
	l.sort_custom(func(a: ItemStack, b: ItemStack) -> bool: return a.quality < b.quality)
	return l


func fulfil(o: Dictionary, inv: Inventory) -> bool:
	if not order_ready(o, inv):
		return false
	var left := int(o.n)
	for s: ItemStack in _order_stacks(o, inv):
		if left > 0:
			var k := mini(left, s.count)
			inv.take(s, k)
			left -= k
	orders.erase(o)
	money += int(o.coins)
	today().income += int(o.coins)
	add_reputation(o.rep)
	note("Order for %s delivered: %d coins." % [o.name, int(o.coins)])
	return true


func to_dict() -> Dictionary:
	return {money = money, tier = tier, rep = reputation, open = is_open, prices = prices.duplicate(), demand = demand.duplicate(), upgrades = upgrades.keys(), days = days.duplicate(true), sold = sold.duplicate(true),
		sales = sales.duplicate(true), guests = guests.duplicate(true), asked = asked.duplicate(), turned = turned.duplicate(), orders = orders.duplicate(true), next_order = next_order, fashion = String(fashion), log = log_lines.duplicate()}


func from_dict(d: Dictionary) -> void:
	money = int(d.get("money", money))
	reputation = d.get("rep", 0.0)
	tier = int(d.get("tier", 0))
	is_open = d.get("open", false)
	for k: String in d.get("prices", {}):
		prices[StringName(k)] = int(d.prices[k])
	for k: String in d.get("demand", {}):
		demand[StringName(k)] = d.demand[k]
	for k: String in d.get("upgrades", []):
		upgrades[StringName(k)] = true
	for e: Dictionary in d.get("days", []):
		var day := _blank(1)
		for k: String in day:
			day[k] = int(e.get(k, 0))
		days.append(day)
	for k: String in d.get("sold", {}):
		if Items.has(StringName(k)):
			sold[StringName(k)] = {n = int(d.sold[k].n), income = int(d.sold[k].income)}
	for o: Dictionary in d.get("orders", []):
		if Items.has(StringName(o.item)):
			orders.append(o)
	for e: Dictionary in d.get("sales", []):
		if Items.has(StringName(e.id)):
			sales.append(e)
	for e: Dictionary in d.get("guests", []):
		if CustomerTypes.all().has(e.type):
			e.seed = int(e.seed)
			guests.append(e)
	for k: String in d.get("asked", {}):
		asked[StringName(k)] = int(d.asked[k])
	for k: String in d.get("turned", {}):
		turned[k] = int(d.turned[k])
	next_order = int(d.get("next_order", 1))
	fashion = StringName(d.get("fashion", "dish"))
	log_lines.assign(d.get("log", []))
	changed.emit()
