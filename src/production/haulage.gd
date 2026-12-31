class_name Haulage
extends RefCounted
## Carriers. Each trip has two ways: walk to a store, load, walk to another store, unload.
## Stores are named "storage", "delivery", "yard", "in:<workplace>" and "out:<workplace>".

const SPEED := 1.25                ## Metres per second with a load, when nobody watches.
const LOADING := 5.0
const ROUNDS := 3                  ## Material for this many rounds is kept at every workplace.

var prod: Production
var game: Gameplay


func setup(p: Production) -> void:
	prod = p
	game = p.game


func store(key: String) -> Inventory:
	match key:
		"storage": return game.shop.storage
		"delivery": return game.shop.delivery
		"yard": return game.property.yard
	var p := prod.works[key.get_slice(":", 1)]
	return p.input if key.begins_with("in:") else p.output


func place(key: String) -> Vector3:
	match key:
		"storage": return game.sites.shop_point("store")
		"delivery": return game.sites.shop_point("crate")
		"yard": return HomeYard.to_world(game.world.data, Property.PILE + Vector2(0, 2.0))
	return game.sites.beside(key.get_slice(":", 1), "input" if key.begins_with("in:") else "output")


func work(w: Worker, dt: float, skipped: bool) -> void:
	if not w.act.has("from"):
		w.act = _next_trip(w)
		if w.act.is_empty():
			var full: bool = game.shop.storage.max_bulk - game.shop.storage.bulk() <= 5.0 and prod.works.values().any(func(p: Workplace) -> bool: return p.owned and not p.shared() and not p.output.stacks.is_empty())
			w.note = "The storeroom is full" if full else "Nothing to carry"
			return
	var seen := w.body() != null and not skipped
	w.act.t += dt
	var goal: String = w.act.from if w.act.phase == "fetch" else w.act.to
	var key := post_key(w)
	if seen:
		if not prod.at_post(w, key):
			w.act.t = 0.0
			return
		if w.act.t < LOADING * 0.6:
			return
	elif w.act.t < w.act.way + LOADING:
		return
	if w.act.phase == "fetch":
		_load(w, store(goal))
		if w.goods.stacks.is_empty():
			w.act = {}
			return
		w.act.way = _way(w.act.from, w.act.to)
		w.act.phase = "bring"
	else:
		_unload(w, store(goal))
	w.act.t = 0.0
	prod.changed.emit()


func _load(w: Worker, from: Inventory) -> void:
	w.goods.max_bulk = Worker.LOAD
	var want := int(w.act.n)
	for s: ItemStack in from.stacks.duplicate():
		if w.act.any != [] and not (s.fresh > 0.05 and s.prep == &"" and RecipeDef.fits({any = w.act.any}, s.id)):
			continue
		if s.def().two_handed or (w.act.any != [] and want <= 0):
			continue
		want -= from.move_to(w.goods, s, mini(s.count, want) if w.act.any != [] else s.count)


func _unload(w: Worker, to: Inventory) -> void:
	for s: ItemStack in w.goods.stacks.duplicate():
		w.pieces += w.goods.move_to(to, s, s.count)
	if not w.goods.stacks.is_empty():   # No room: what is left goes to the storeroom, or waits on the porch.
		for s: ItemStack in w.goods.stacks.duplicate():
			w.goods.move_to(game.shop.storage, s, s.count)
		for s: ItemStack in w.goods.stacks.duplicate():
			w.goods.move_to(game.shop.delivery, s, s.count)
	w.learn(0.003)
	w.act = {}


func _way(a: String, b: String) -> float:
	return place(a).distance_to(place(b)) * 1.3 / SPEED


## The most urgent trip nobody else is on: hungry workplaces first, then full racks, then the crate on the porch.
func _next_trip(w: Worker) -> Dictionary:
	var taken := {}
	for o in prod.staff():
		if o != w and o.trade == "carrier" and o.act.has("from"):
			taken[o.act.from + ">" + o.act.to + str(o.act.any)] = true
	var best := {}
	var urgent := 0.0
	var stock: Inventory = game.shop.storage
	for p: Workplace in prod.works.values():
		if not p.owned or p.shared():
			continue
		var fill := p.output.bulk() / p.output.max_bulk
		if not p.output.stacks.is_empty() and stock.max_bulk - stock.bulk() > 5.0 and not taken.has("out:%s>storage[]" % p.id) and 0.3 + fill * 2.0 > urgent:
			urgent = 0.3 + fill * 2.0
			best = _trip("out:" + p.id, "storage", [], 0)
		for need in _needs(p):
			if need.score > urgent and not taken.has("storage>in:%s%s" % [p.id, need.any]) and Workplace.count_part({any = need.any}, [stock]) > 0:
				urgent = need.score
				best = _trip("storage", "in:" + p.id, need.any, need.n)
			elif need.score > urgent and not taken.has("yard>in:%s%s" % [p.id, need.any]) and Workplace.count_part({any = need.any}, [game.property.yard]) > 0:
				urgent = need.score
				best = _trip("yard", "in:" + p.id, need.any, need.n)
	if not game.shop.delivery.stacks.filter(func(s: ItemStack) -> bool: return not s.def().two_handed).is_empty() and urgent < 0.7 and stock.max_bulk - stock.bulk() > 5.0 and not taken.has("delivery>storage[]"):
		best = _trip("delivery", "storage", [], 0)
	return best


## Material a workplace is short of: [{any, n, score}]
func _needs(p: Workplace) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for i in p.queue.size():
		var c := WorksData.craft(p.id, p.queue[i].id)
		if not p.knows(c):
			continue
		for part in c.parts:
			if Workplace._free(part):
				continue
			var have := Workplace.count_part(part, p.stores())
			var want := int(part.n) * ROUNDS
			if p.is_farm():
				want = 2
			if have < want:
				out.append({any = part.any, n = want * 2 - have, score = (2.4 if have < int(part.n) else 0.9) - i * 0.1})
	if p.def.has("fuel") and not p.queue.is_empty():
		var have := p.input.count(&"firewood") + p.input.count(&"coal") * 2
		if have < 2:
			out.append({any = ["firewood", "coal"], n = 3, score = 2.2 if have == 0 and p.fuel < p.def.fuel else 0.8})
	return out


func _trip(from: String, to: String, any: Array, n: int) -> Dictionary:
	return {from = from, to = to, any = any, n = n, phase = "fetch", t = 0.0, way = _way(to, from) * 0.7}


func post_key(w: Worker) -> String:
	return "trip:%s:%s>%s" % [w.act.phase, w.act.from, w.act.to]


func post_of(w: Worker) -> Dictionary:
	if not w.act.has("from"):
		return WorkDuties._spot("rest", game.sites.shop_point("porch", w.id), game.sites.shop_yaw(0.0))
	var goal: String = w.act.from if w.act.phase == "fetch" else w.act.to
	w.note = "%s %s" % ["Fetching from" if w.act.phase == "fetch" else "Carrying %s to" % (w.goods.stacks[0].title().to_lower() if not w.goods.stacks.is_empty() else "goods"), title_of(goal)]
	var at := place(goal)
	var face := game.sites.face_store(goal, at)
	return WorkDuties._spot(post_key(w), at, face, "pickup", "", _hold(w) if w.act.phase == "bring" else "")


## Heavy things go on the shoulder, small ones into a basket.
static func _hold(w: Worker) -> String:
	return "sack" if w.goods.stacks.any(func(s: ItemStack) -> bool: return s.def().bulk > 1.5) else "basket"


func title_of(key: String) -> String:
	match key:
		"storage": return "the storeroom"
		"delivery": return "the crate"
		"yard": return "the building yard"
	return "the %s" % String(prod.works[key.get_slice(":", 1)].def.title).to_lower()
