class_name WorkDuties
extends RefCounted
## What hired people do during working hours, one function per kind of trade. Every step is a small piece of real work:
## goods leave a store, time passes, goods appear in another store. Nothing is created or moved for free.

const BED_TIME := 13.0             ## Seconds for sowing, watering or harvesting one bed.
const SHELF_TIME := 4.0
const BUILD_TIME := 11.0           ## Seconds for what the player does in one stroke.
## Gatherers: pieces for one trip of an average hand.
const FINDS := {
	timber = {title = "Timber", finds = {log = 5, firewood = 2, resin = 0.7}},
	herbs = {title = "Herbs", finds = {yarrow = 5, sage = 4, thyme = 3, nettle = 4, fenroot = 0.8}},
	mushrooms = {title = "Mushrooms and berries", finds = {greycap = 5, chanterelle = 3, morel = 3, bogcap = 0.7, blackberry = 5, elderberry = 2}},
	fibre = {title = "Flax, reeds and clay", finds = {flax = 7, reed_bundle = 3, clay = 2, feather = 2}},
	ore = {title = "Ore and coal", finds = {iron_ore = 4, coal = 4, copper_ore = 1.6, quartz = 0.4, silver_ore = 0.12}},
	game = {title = "Hides, meat and tallow", finds = {hide = 1.6, rabbit_meat = 2, venison = 1.2, tallow = 1.5, sinew = 1.2, bone = 2}},
}
const TRIP := 235.0                ## Seconds away, about four hours.
const SELLS: Array[StringName] = [&"food", &"medicine", &"tool", &"trade"]

var prod: Production
var game: Gameplay
var _last: Dictionary[String, StringName] = {}   ## "fixture:slot" -> what stood there, so sold-out places are refilled.
var _look := 0.0


func setup(p: Production) -> void:
	prod = p
	game = p.game


func work(w: Worker, dt: float, hour: float, skipped: bool) -> void:
	match w.trade:
		"carrier": prod.haulage.work(w, dt, skipped)
		"gatherer": _gather(w, dt, hour, skipped)
		"cashier": _tend_shop(w, dt, skipped)
		"builder": _build(w, dt, skipped)
		"farmer", "gardener": _tend_beds(w, dt, skipped)
		_: _station(w, dt, skipped)


# ---------------------------------------------------------------- benches, stoves and flasks

func _station(w: Worker, dt: float, skipped: bool) -> void:
	var p := prod.works[w.place]
	if not prod.at_post(w, "stand:" + w.place, skipped):
		w.note = "On the way"
		return
	if not w.act.has("craft"):
		var c := p.next_order()
		if c == null:
			w.note = p.note
			return
		if not p.burn_fuel():
			return
		var q := p.consume(c, p.stores())
		w.act = {craft = String(c.id), t = 0.0, q = q}
	var c := WorksData.craft(w.place, StringName(w.act.craft))
	if c == null:
		w.act = {}
		return
	w.note = "Making %s" % c.title().to_lower()
	w.act.t = minf(w.act.t + dt * w.pace() * p.speed() / c.work, 1.0)
	if w.act.t < 1.0:
		return
	var n := c.makes + (1 if w.place == "alchemy" and p.level >= 3 else 0)
	if p.output.room_for(c.id) < n:
		w.note = "No room for finished goods"
		return
	var quality := p.finish_quality(w.act.q, 0.22 + 0.7 * w.skill())
	if w.place == "kitchen":
		quality = minf(quality, 0.7)   # Good plain cooking. The best dishes stay with the player.
	p.output.add(ItemStack.make(c.id, n, quality))
	p.tick_order(c.id, n)
	w.pieces += n
	w.learn(0.006)
	w.act = {}
	prod.changed.emit()


# ---------------------------------------------------------------- building sites

func _build(w: Worker, dt: float, skipped: bool) -> void:
	var sites := game.property.sites()
	if sites.is_empty():
		w.note = "Nothing to build"
		return
	w.note = "Building the %s" % String(sites[0].def.title).to_lower()
	if prod.at_post(w, "site:%d" % sites[0].id, skipped):
		w.pieces += 1 if randf() < dt / BUILD_TIME else 0
		sites[0].hammer(dt * w.pace() / BUILD_TIME)
		w.learn(0.0004 * dt)


# ---------------------------------------------------------------- beds

func _tend_beds(w: Worker, dt: float, skipped: bool) -> void:
	var p := prod.works[w.place]
	if not p.owned or not p.paid:
		w.note = "Closed, the upkeep was not paid" if p.owned else "Not yours"
		return
	if not w.act.has("bed"):
		w.act = _next_bed(w, p)
		if w.act.is_empty():
			return
	if not prod.at_post(w, "bed:%s:%d" % [w.place, w.act.bed], skipped):
		return
	w.act.t += dt * w.pace() * p.speed()
	if w.act.t < BED_TIME:
		return
	var b := p.beds[w.act.bed]
	match w.act.what:
		"harvest":
			if b.is_ripe():
				var id := b.crop
				var s := b.harvest(WorksData.craft(w.place, id), 1 if p.level >= 3 else 0, w.skill())
				var n := s.count
				p.output.add(s)
				if s.count > 0:
					p.input.add(s)
				p.made += n
				w.pieces += n
				w.learn(0.005)
		"water":
			b.water = 1.0
		"sow":
			var id := StringName(w.act.crop)
			for inv: Inventory in [p.input, p.output]:
				var seeds := inv.stacks.filter(func(s: ItemStack) -> bool: return s.id == id)
				if b.crop == &"" and not seeds.is_empty():
					b.sow(id, inv.take(seeds[0], 1).quality)
					p.tick_order(id, 0)
	w.act = {}
	prod.changed.emit()


func _next_bed(w: Worker, p: Workplace) -> Dictionary:
	var taken := {}
	for o in prod.crew_of(w.place):
		if o != w and o.act.has("bed"):
			taken[o.act.bed] = true
	var empty := -1
	var dry := -1
	for i in p.open_beds():
		if taken.has(i):
			continue
		var b := p.beds[i]
		if b.is_ripe() and p.output.room_for(b.crop) > 0:
			w.note = "Harvesting"
			return {bed = i, what = "harvest", t = 0.0}
		if b.is_dry() and dry < 0:
			dry = i
		elif b.crop == &"" and empty < 0:
			empty = i
	if dry >= 0:
		w.note = "Watering"
		return {bed = dry, what = "water", t = 0.0}
	if empty >= 0:
		for o in p.queue:
			var c := WorksData.craft(p.id, o.id)
			if p.knows(c) and p.input.count(o.id) + p.output.count(o.id) > 0:
				w.note = "Sowing %s" % c.title().to_lower()
				return {bed = empty, what = "sow", crop = String(o.id), t = 0.0}
		w.note = "No orders" if p.queue.is_empty() else "Waiting for seed"
	else:
		w.note = "Everything is growing"
	p.note = w.note
	return {}


# ---------------------------------------------------------------- the shop

func _tend_shop(w: Worker, dt: float, skipped: bool) -> void:
	var flow := game.shop.customers
	if w.act.has("slot"):
		var f := _fixture(w.act.fixture)
		if not prod.at_post(w, "shelf:" + w.act.fixture, skipped):
			return
		w.act.t += dt
		if w.act.t > SHELF_TIME:
			_restock(f, w.act.slot, StringName(w.act.id))
			w.learn(0.002)
			w.act = {}
		return
	w.note = "Behind the counter"
	if flow.waiting() and prod.at_post(w, "till", skipped):
		if flow.queue[0].waited > 3.2 - 2.4 * w.skill():
			flow.serve()
			w.pieces += 1
			w.learn(0.003)
		return
	_look += dt
	if _look > 5.0:
		_look = 0.0
		w.act = _shelf_gap(w)
		if not w.act.is_empty():
			w.note = "Filling the shelves"


func _fixture(id: String) -> ShelfFixture:
	for f in game.shop.fixtures:
		if f.id == id:
			return f
	return null


## A place that could take goods from the storeroom.
func _shelf_gap(w: Worker) -> Dictionary:
	var out := {}
	var store := game.shop.storage
	var shown := {}
	for f in game.shop.fixtures:
		if not f.enabled:
			continue
		for i in f.slots.size():
			var s := f.slots[i]
			var key := "%s:%d" % [f.id, i]
			if s:
				_last[key] = s.id
				shown[s.id] = true
				if out.is_empty() and s.count < ShelfFixture.capacity(s.id) * 0.6 and store.stacks.any(func(o: ItemStack) -> bool: return s.can_merge(o)):
					out = {fixture = f.id, slot = i, id = String(s.id), t = 0.0}
			elif out.is_empty() and _last.has(key) and store.stacks.any(func(o: ItemStack) -> bool: return o.id == _last[key] and o.fresh > 0.3):
				out = {fixture = f.id, slot = i, id = String(_last[key]), t = 0.0}
	if out.is_empty() and w.fill:
		var best := 0.0
		for s in store.stacks:
			var d := s.def()
			if d.category in SELLS and d.sellable and not d.two_handed and not shown.has(s.id) and s.fresh > 0.3 and not _is_supply(s.id) and s.unit_value() > best:
				for f in game.shop.fixtures:
					var free := f.slots.find(null) if f.enabled else -1
					if free >= 0:
						best = s.unit_value()
						out = {fixture = f.id, slot = free, id = String(s.id), t = 0.0}
						break
	return out


## Nails for the carpenter should not end up on a shelf.
func _is_supply(id: StringName) -> bool:
	for p: Workplace in prod.works.values():
		if p.owned:
			for o in p.queue:
				if WorksData.craft(p.id, o.id).parts.any(func(q: Dictionary) -> bool: return RecipeDef.fits(q, id)):
					return true
	return false


func _restock(f: ShelfFixture, slot: int, id: StringName) -> void:
	var store := game.shop.storage
	for s: ItemStack in store.stacks.duplicate():
		if s.id != id or s.fresh <= 0.3 or (f.slots[slot] and not f.slots[slot].can_merge(s)):
			continue
		var part := s.copy()
		var n := f.put(slot, part)
		if n > 0:
			store.take(s, n)
			return


func shelves_to_dict() -> Dictionary:
	var d := {}
	for k in _last:
		d[k] = String(_last[k])
	return d


func shelves_from_dict(d: Dictionary) -> void:
	for k: String in d:
		if Items.has(StringName(d[k])):
			_last[k] = StringName(d[k])


# ---------------------------------------------------------------- outside the walls

func _gather(w: Worker, dt: float, hour: float, skipped: bool) -> void:
	match w.act.get("phase", ""):
		"":
			if hour > 14.4:
				w.note = "Done for today"
				return
			w.act = {phase = "out", t = 0.0, n = randi() % 1000}
		"out":
			w.note = "Out for %s" % String(FINDS[w.task].title).to_lower()
			if w.act.t > 0.0 or prod.at_post(w, "gate:%d" % w.act.n, skipped):
				w.act.t += dt * (0.8 + 0.4 * w.skill())
			if w.act.t > TRIP:
				_find(w)
				w.act = {phase = "home", t = 0.0, n = w.act.n + 1}
				w.learn(0.03)
		"home":
			w.note = "Bringing the finds home"
			w.act.t += dt
			if (w.act.t > 60.0 and (skipped or w.body() == null)) or (w.body() and prod.at_post(w, "store:%d" % w.act.n)):
				for s: ItemStack in w.goods.stacks.duplicate():
					w.goods.move_to(game.shop.storage, s, s.count)
				for s: ItemStack in w.goods.stacks.duplicate():
					game.shop.delivery.add(s)
				w.goods.stacks.clear()
				w.act = {}
				prod.changed.emit()


func _find(w: Worker) -> void:
	w.goods.max_bulk = 120.0
	var luck := 0.7 + 0.7 * w.skill()
	for id: String in FINDS[w.task].finds:
		var want: float = FINDS[w.task].finds[id] * luck * randf_range(0.7, 1.3)
		var n := int(want) + (1 if randf() < fmod(want, 1.0) else 0)
		if n > 0:
			w.goods.add(ItemStack.make(StringName(id), n, clampf(randfn(0.3 + 0.35 * w.skill(), 0.1), 0.05, 0.9)))
			w.pieces += n


# ---------------------------------------------------------------- where they stand

func post_of(w: Worker) -> Dictionary:
	var sites := game.sites
	match w.trade:
		"carrier":
			return prod.haulage.post_of(w)
		"gatherer":
			match w.act.get("phase", ""):
				"out":
					return _spot("gate:%d" % w.act.n, sites.gate(w.id), 0.0, "idle", "", "", true)
				"home":
					return _spot("store:%d" % w.act.n, sites.shop_point("store"), sites.face_store("storage", sites.shop_point("store")), "pickup", "", "sack")
			return _spot("rest", sites.shop_point("porch", w.id), sites.shop_yaw(0.0), "idle")
		"builder":
			var open := game.property.sites()
			if open.is_empty():
				return _spot("rest", sites.shop_point("porch", w.id), sites.shop_yaw(0.0), "idle")
			var r := open[0].outline_here()
			var foot := open[0].global_transform * Vector3(clampf(-1.0 + w.id % 3, r.position.x, r.end.x), 0, r.end.y + 0.7)
			return _spot("site:%d" % open[0].id, game.world.data.ground(foot), open[0].rotation.y + PI, "hammer", "hammer")
		"cashier":
			if w.act.has("slot"):
				var f := _fixture(w.act.fixture)
				var at := game.shop.to_global(f.stand)
				return _spot("shelf:" + w.act.fixture, at, atan2(f.global_position.x - at.x, f.global_position.z - at.z), "reach")
			return _spot("till", sites.shop_point("till"), sites.shop_yaw(int(game.shop.furnishing.first("counter").turn) * PI / 2), "idle")
	var p := prod.works[w.place]
	var t: Dictionary = WorksData.trades()[w.trade]
	if w.act.has("bed"):
		var b: Array = p.def.beds[w.act.bed]
		var turn: float = b[3]
		var side := Vector3(0, 0, 0.95).rotated(Vector3.UP, turn)   # Beside the bed, looking at it.
		var at := sites.point(p.def.place, Vector3(b[0], b[1], b[2]) + side)
		return _spot("bed:%s:%d" % [w.place, w.act.bed], at, sites.yaw_of(p.def.place) + turn + PI, "fork" if w.trade == "farmer" and w.act.what != "water" else "reach", t.tool if w.act.what != "water" else "")
	var crew := prod.crew_of(w.place)
	var s: Array = p.def.stand
	var pos := Vector3(s[0], s[1], s[2])
	var yaw: float = s[3]
	if crew.find(w) == 1 and p.def.has("input"):   # The second pair of hands prepares material at the supplies.
		var i: Array = p.def.input
		pos = Vector3(i[0], i[1], i[2]) + (pos - Vector3(i[0], i[1], i[2])).normalized() * 0.95
		yaw = atan2(i[0] - pos.x, i[2] - pos.z)
	elif crew.find(w) == 1:
		pos += Vector3(1.6, 0, 0.2)
		yaw = PI
	var busy := w.act.has("craft")
	return _spot("stand:" + w.place, sites.point(p.def.place, pos), sites.yaw_of(p.def.place) + yaw, t.pose if busy else "idle", t.tool if busy else "")


static func _spot(key: String, pos: Vector3, yaw: float, pose := "idle", tool := "", carry := "", hidden := false) -> Dictionary:
	return {key = key, pos = pos, yaw = yaw, pose = pose, tool = tool, carry = carry, hidden = hidden}
