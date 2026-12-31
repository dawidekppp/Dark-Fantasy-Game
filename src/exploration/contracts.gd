class_name Contracts
extends Node
## Paid work from the notice board by the road: goods somebody will fetch here, rare finds from expeditions, dangerous animals.

signal changed

const MAX_OFFERS := 4
const MAX_TAKEN := 4
const PREY := {   ## species -> [least rank, most animals, coins for each]
	rat = [0, 4, 14], boar = [0, 2, 34], spider = [1, 2, 95], wolf = [0, 3, 40], crab = [0, 3, 30], bear = [1, 1, 130], fenmaw = [2, 1, 240], ashback = [2, 1, 260], hollow = [2, 1, 290], hoarback = [3, 1, 420],
}

const GOODS: Array[StringName] = [&"food", &"medicine", &"trade", &"tool"]
const FINDS: Array[StringName] = [&"plant", &"mineral", &"animal", &"monster", &"artifact"]
const NEVER: Array[StringName] = [&"old_coin", &"recipe_page", &"formula_page", &"water"]

var game: Gameplay
var offers: Array[Dictionary] = []      ## {id, kind, from, item, n, tier, species, coins, rep, until}
var taken: Array[Dictionary] = []       ## The same with `have` (hunted so far) and `done`.
var finished := 0
var _next := 1


func setup(g: Gameplay) -> void:
	game = g
	g.world.creatures.creature_died.connect(_on_kill)


func morning(day: int) -> void:
	offers = offers.filter(func(c: Dictionary) -> bool: return int(c.until) >= day)
	for c: Dictionary in taken.duplicate():
		if int(c.until) < day and not c.done:
			taken.erase(c)
			game.book.add_reputation(-5.0)
			game.book.note("Too late: %s" % describe(c))
	var tries := 0
	while offers.size() < MAX_OFFERS and tries < 12:
		tries += 1
		var c := _make(day)
		if c.is_empty() or offers.filter(func(o: Dictionary) -> bool: return o.kind == c.kind).size() >= 2:
			continue   # A mix of work, not four of the same.
		if not (offers + taken).any(func(o: Dictionary) -> bool: return o.kind == c.kind and o.get("item", "") == c.get("item", "") and o.get("species", "") == c.get("species", "")):
			offers.append(c)
	changed.emit()


func _make(day: int) -> Dictionary:
	var r := game.rng
	var rank := game.book.rank()
	var c := {id = _next, from = PersonNames.pick(r.randi(), r.randf() < 0.5), until = day + 2, rep = 10.0 + rank * 2.0, have = 0, done = false}
	_next += 1
	var roll := r.randf()
	if roll < 0.7:
		var find := roll > 0.4
		var least: float = 12.0 if find else 4.0
		var most: float = ([60.0, 110.0, 220.0, 400.0, 900.0] if find else [40.0, 90.0, 200.0, 400.0, 900.0])[rank]
		var sorts: Array = FINDS if find else GOODS
		var pool := Items.all().values().filter(func(d: ItemDef) -> bool: return d.category in sorts and d.value >= least and d.value <= most and not d.id in NEVER)
		var item: ItemDef = pool[r.randi() % pool.size()]
		c.kind = "fetch" if find else "supply"
		c.item = String(item.id)
		c.n = clampi(roundi(130.0 * (1.0 + rank * 0.5) / item.value * r.randf_range(0.7, 1.2)), 1, 4 if find else 10)
		c.tier = 1 if item.food != &"" or item.category in [&"medicine", &"trade", &"tool"] else 0
		c.coins = roundi(item.value * c.n * (1.9 if find else 1.6)) + 10
		c.until = day + r.randi_range(6, 10)
	else:
		var fit := PREY.keys().filter(func(k: String) -> bool: return rank >= PREY[k][0])
		var sp: String = fit[r.randi() % fit.size()]
		c.kind = "hunt"
		c.species = sp
		c.n = r.randi_range(1, PREY[sp][1])
		c.coins = roundi(PREY[sp][2] * c.n * r.randf_range(1.0, 1.3))
		c.until = day + r.randi_range(5, 8)
		c.rep += 4.0
	return c


func title(c: Dictionary) -> String:
	return {supply = "Goods wanted", fetch = "Rare things wanted", hunt = "Hunters wanted"}[c.kind]


func describe(c: Dictionary) -> String:
	if c.kind == "hunt":
		return "kill %d x %s%s" % [int(c.n), Species.of(StringName(c.species)).title.to_lower(), "" if int(c.have) == 0 else " (%d done)" % int(c.have)]
	var q := "" if int(c.tier) < 2 else " of %s quality" % ItemStack.TIERS[int(c.tier)].to_lower()
	return "%d x %s%s" % [int(c.n), Items.of(StringName(c.item)).title.to_lower(), q]


func hint(c: Dictionary) -> String:
	if c.kind == "hunt":
		var b := Species.of(StringName(c.species)).biomes.keys().map(func(k: int) -> String: return Biomes.of(k).title)
		return "Seen around: %s." % ", ".join(b.slice(0, 3))
	return "%s Hand them over here. Goods in your pack and in the shop's storage count: %d of %d." % ["Look for it on expeditions." if c.kind == "fetch" else "Make it, grow it or buy it.", mini(_fitting(c), int(c.n)), int(c.n)]


func take(c: Dictionary) -> bool:
	if taken.size() >= MAX_TAKEN or c not in offers:
		return false
	offers.erase(c)
	taken.append(c)
	changed.emit()
	return true


func drop(c: Dictionary) -> void:
	taken.erase(c)
	game.book.add_reputation(-3.0)
	changed.emit()


func _stores() -> Array[Inventory]:
	var out: Array[Inventory] = [game.pack]
	if game.world.at_home:
		out.append_array([game.shop.storage, game.shop.pantry, game.shop.delivery] as Array[Inventory])
	return out


func _fitting(c: Dictionary) -> int:
	var n := 0
	for inv in _stores():
		for s in inv.stacks:
			if _fits(c, s):
				n += s.count
	return n


func _fits(c: Dictionary, s: ItemStack) -> bool:
	return String(s.id) == c.item and s.prep == &"" and s.fresh > 0.3 and s.tier() >= int(c.tier)


func can_deliver(c: Dictionary) -> bool:
	return c.kind != "hunt" and _fitting(c) >= int(c.n)


## Goods are paid on the spot.
func deliver(c: Dictionary) -> bool:
	if not can_deliver(c) or c not in taken:
		return false
	var left := int(c.n)
	for inv in _stores():
		for s: ItemStack in inv.stacks.duplicate():
			if left > 0 and _fits(c, s):
				var k := mini(left, s.count)
				inv.take(s, k)
				left -= k
	_pay(c)
	return true


## Hunts are paid at the board.
func claim(c: Dictionary) -> bool:
	if not c.done or c not in taken:
		return false
	_pay(c)
	return true


func _pay(c: Dictionary) -> void:
	taken.erase(c)
	finished += 1
	game.earn(int(c.coins))
	game.book.add_reputation(c.rep)
	game.book.note("Contract for %s: %d coins." % [c.from, int(c.coins)])
	game.count("contracts")
	game.sound(&"coins")
	game.ui.sale(int(c.coins))
	changed.emit()


func _on_kill(beast: Creature) -> void:
	if beast.global_position.distance_to(game.world.player.global_position) > 45.0:
		return
	for c in taken:
		if c.kind == "hunt" and c.species == String(beast.def.id) and not c.done:
			c.have = int(c.have) + 1
			c.done = int(c.have) >= int(c.n)
			game.ui.notice("Contract: %s %d of %d" % [beast.def.title, int(c.have), int(c.n)])
			if c.done:
				game.world.hud.toast("The hunt is done. Collect your pay at the board by the road.")
			changed.emit()
			return


func to_dict() -> Dictionary:
	return {offers = offers.duplicate(true), taken = taken.duplicate(true), next = _next, finished = finished}


func from_dict(d: Dictionary) -> void:
	offers.assign(d.get("offers", []).filter(_valid))
	taken.assign(d.get("taken", []).filter(_valid))
	_next = int(d.get("next", 1))
	finished = int(d.get("finished", 0))


## A contract from an old save may name something that no longer exists.
func _valid(c: Dictionary) -> bool:
	return c.kind in ["supply", "fetch", "hunt"] and not c.has("place") and (not c.has("item") or Items.has(StringName(c.item))) and (not c.has("species") or PREY.has(c.species))
