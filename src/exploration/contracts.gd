class_name Contracts
extends Node
## Paid work from the board on the square: carry goods to a far place, thin out dangerous animals, look at a place nobody has seen.

signal changed

const MAX_OFFERS := 4
const MAX_TAKEN := 4
const PREY := {   ## species -> [least rank, most animals, coins for each]
	boar = [0, 2, 34], wolf = [0, 3, 40], crab = [0, 3, 30], bear = [1, 1, 130], fenmaw = [2, 1, 240], ashback = [2, 1, 260], hollow = [2, 1, 290], hoarback = [3, 1, 420],
}

var game: Gameplay
var offers: Array[Dictionary] = []      ## {id, kind, from, item, n, tier, species, place, coins, rep, until, days}
var taken: Array[Dictionary] = []       ## The same with `have` (hunted so far) and `done`.
var finished := 0
var _next := 1


func setup(g: Gameplay) -> void:
	game = g
	g.world.creatures.creature_died.connect(_on_kill)
	g.world.places.discovered.connect(_on_found)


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
		if not (offers + taken).any(func(o: Dictionary) -> bool: return o.kind == c.kind and o.get("place", "") == c.get("place", "") and o.get("species", "") == c.get("species", "")):
			offers.append(c)
	changed.emit()


func _make(day: int) -> Dictionary:
	var r := game.rng
	var rank := game.book.rank()
	var home := Vector2(game.world.data.settlement.x, game.world.data.settlement.z)
	var c := {id = _next, from = PersonNames.pick(r.randi(), r.randf() < 0.5), until = day + 2, rep = 10.0 + rank * 2.0, have = 0, done = false}
	_next += 1
	var roll := r.randf()
	if roll < 0.4 and not game.outposts.all.is_empty():
		var o: Outpost = game.outposts.all.values()[r.randi() % game.outposts.all.size()]
		var pool: Array = o.def().wants.filter(func(k: String) -> bool: return Items.of(StringName(k)).value <= [40.0, 90.0, 200.0, 400.0, 900.0][rank])
		var item := Items.of(StringName(pool[r.randi() % pool.size()]))
		var far := home.distance_to(Vector2(o.place.x, o.place.z))
		c.kind = "supply"
		c.place = o.id
		c.item = String(item.id)
		c.n = clampi(roundi(130.0 * (1.0 + rank * 0.5) / item.value * r.randf_range(0.7, 1.2)), 1, 10)
		c.tier = 1 if item.food != &"" or item.category in [&"medicine", &"trade", &"tool"] else 0
		c.coins = roundi(item.value * c.n * 1.7 + far * 0.03)
		c.until = day + r.randi_range(6, 9)
	elif roll < 0.7:
		var fit := PREY.keys().filter(func(k: String) -> bool: return rank >= PREY[k][0])
		var sp: String = fit[r.randi() % fit.size()]
		c.kind = "hunt"
		c.species = sp
		c.n = r.randi_range(1, PREY[sp][1])
		c.coins = roundi(PREY[sp][2] * c.n * r.randf_range(1.0, 1.3))
		c.until = day + r.randi_range(5, 8)
		c.rep += 4.0
	else:
		var known := {}
		for o in offers + taken:
			known[o.get("place", "")] = true
		var list := game.world.data.pois.filter(func(p: Dictionary) -> bool: return not game.chart.is_found(p.id) and not known.has(p.id) and home.distance_to(Vector2(p.x, p.z)) < 1500.0 + rank * 700.0)
		if list.is_empty():
			return {}
		var p: Dictionary = list[r.randi() % list.size()]
		c.kind = "survey"
		c.place = p.id
		c.coins = roundi(40.0 + home.distance_to(Vector2(p.x, p.z)) * 0.045 + PlaceInfo.danger(p.type) * 35.0)
		c.until = day + r.randi_range(6, 10)
	return c


func title(c: Dictionary) -> String:
	return {supply = "Goods wanted", hunt = "Hunters wanted", survey = "Somebody to look"}[c.kind]


func describe(c: Dictionary) -> String:
	match c.kind:
		"supply":
			var q := "" if int(c.tier) < 2 else " of %s quality" % ItemStack.TIERS[int(c.tier)].to_lower()
			return "bring %d x %s%s to %s" % [int(c.n), Items.of(StringName(c.item)).title.to_lower(), q, game.chart.place(c.place).get("name", "a far place")]
		"hunt":
			return "kill %d x %s%s" % [int(c.n), Species.of(StringName(c.species)).title.to_lower(), "" if int(c.have) == 0 else " (%d done)" % int(c.have)]
	var p := game.chart.place(c.place)
	return "find out what became of %s" % p.get("name", "a far place")


func hint(c: Dictionary) -> String:
	match c.kind:
		"supply":
			return "Goods in your pack, a cart or a boat at their jetty all count."
		"hunt":
			var b := Species.of(StringName(c.species)).biomes.keys().map(func(k: int) -> String: return Biomes.of(k).title)
			return "Seen around: %s." % ", ".join(b.slice(0, 3))
	var p := game.chart.place(c.place)
	var home := Vector2(game.world.data.settlement.x, game.world.data.settlement.z)
	return "%s to the %s. %s." % [PlaceInfo.distance_text(home.distance_to(Vector2(p.x, p.z))), PlaceInfo.bearing(home, Vector2(p.x, p.z)), PlaceInfo.DANGER[PlaceInfo.danger(p.type)]]


func take(c: Dictionary) -> bool:
	if taken.size() >= MAX_TAKEN or c not in offers:
		return false
	offers.erase(c)
	taken.append(c)
	if c.has("place"):
		game.chart.hear(c.place)
		game.chart.target = {place = c.place}
		game.chart.changed.emit()
	changed.emit()
	return true


func drop(c: Dictionary) -> void:
	taken.erase(c)
	game.book.add_reputation(-3.0)
	changed.emit()


func for_place(id: String) -> Array[Dictionary]:
	return taken.filter(func(c: Dictionary) -> bool: return c.kind == "supply" and c.place == id and not c.done)


func _fitting(c: Dictionary, near: Vector3) -> int:
	var n := 0
	for inv in game.outposts.sources(near):
		for s in inv.stacks:
			if _fits(c, s):
				n += s.count
	return n


func _fits(c: Dictionary, s: ItemStack) -> bool:
	return String(s.id) == c.item and s.prep == &"" and s.fresh > 0.3 and s.tier() >= int(c.tier)


func can_deliver(c: Dictionary, near: Vector3) -> bool:
	return _fitting(c, near) >= int(c.n)


## Supply contracts are paid on the spot.
func deliver(c: Dictionary, near: Vector3) -> bool:
	if not can_deliver(c, near):
		return false
	var left := int(c.n)
	for inv in game.outposts.sources(near):
		for s: ItemStack in inv.stacks.duplicate():
			if left > 0 and _fits(c, s):
				var k := mini(left, s.count)
				inv.take(s, k)
				left -= k
	_pay(c)
	return true


## Hunts and surveys are paid at the board.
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
				game.world.hud.toast("The hunt is done. Collect your pay at the board on the square.")
			changed.emit()
			return


func _on_found(p: Dictionary) -> void:
	for c in taken:
		if c.kind == "survey" and c.place == p.id and not c.done:
			c.done = true
			game.world.hud.toast("Now you know what became of it. Collect your pay at the board on the square.")
			changed.emit()


func to_dict() -> Dictionary:
	return {offers = offers.duplicate(true), taken = taken.duplicate(true), next = _next, finished = finished}


func from_dict(d: Dictionary) -> void:
	offers.assign(d.get("offers", []).filter(_valid))
	taken.assign(d.get("taken", []).filter(_valid))
	_next = int(d.get("next", 1))
	finished = int(d.get("finished", 0))


## A contract from an old save may name something that no longer exists.
func _valid(c: Dictionary) -> bool:
	return (not c.has("item") or Items.has(StringName(c.item))) and (not c.has("place") or not game.chart.place(c.place).is_empty()) and (not c.has("species") or PREY.has(c.species))
