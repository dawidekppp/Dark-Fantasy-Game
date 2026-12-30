class_name Workplace
extends RefCounted
## One place of production: stores, orders in the queue, level, fuel. Rules only, no nodes.
## The kitchen works straight from the shop's pantry, cold chest and storeroom; every other place has its own two stores.

const LEVELS := 3
const FUEL := {firewood = 1.0, coal = 1.6, log = 1.4, branch = 0.4}
const UPGRADE_NEEDS := {2: {plank = 6, nails = 2}, 3: {plank = 12, nails = 5}}

var id := ""
var def := {}
var game: Gameplay
var owned := false
var level := 1
var paid := true                   ## Upkeep of today.
var input: Inventory
var output: Inventory
var queue: Array[Dictionary] = []  ## {id, left (-1 = without end), made}
var beds: Array[GardenBed] = []
var fuel := 0.0
var note := ""                     ## Why nothing happens, for the player.
var made := 0                      ## Pieces made here in total.


static func create(g: Gameplay, key: String) -> Workplace:
	var w := Workplace.new()
	w.game = g
	w.id = key
	w.def = WorksData.works()[key]
	w.owned = int(w.def.lease) == 0
	if key == "kitchen":
		w.input = g.shop.pantry
		w.output = g.shop.storage
	else:
		w.input = Inventory.new("%s: supplies" % w.def.title, w.def.space)
		w.output = Inventory.new("%s: finished goods" % w.def.title, w.def.space)
	for i in w.def.get("beds", []).size():
		w.beds.append(GardenBed.new())
	return w


func is_farm() -> bool:
	return not beds.is_empty()


func open_beds() -> int:
	return int(def.open[level - 1]) if is_farm() else 0


func crew_size() -> int:
	return int(def.crew[level - 1])


func speed() -> float:
	return 1.0 + 0.25 * (level - 1)


func upkeep() -> int:
	return int(def.upkeep) + (level - 1) * 2 if owned else 0


func set_level(n: int) -> void:
	level = clampi(n, 1, LEVELS)
	if id != "kitchen":
		for i: Inventory in [input, output]:
			i.max_bulk = float(def.space) * (1.0 + 0.6 * (level - 1))


func stores() -> Array[Inventory]:
	if id == "kitchen":
		return [game.shop.pantry, game.shop.cold, game.shop.storage]
	return [input, output]   # A smith may go on with the ingots just made.


# ---------------------------------------------------------------- what can be made

func knows(c: CraftDef) -> bool:
	if id == "kitchen":
		return game.known.has(c.id)
	if id == "alchemy":
		return game.alchemy.known.has(c.id)
	return level >= c.level


func available() -> Array[CraftDef]:
	return WorksData.crafts_of(id).filter(knows)


## A hired cook leaves the rare and wonderful to the owner of the shop.
func staff_can(c: CraftDef) -> bool:
	return knows(c) and not (id == "kitchen" and Items.of(c.id).rarity >= 2)


## Fresh water is everywhere, so nobody has to carry it.
static func _free(p: Dictionary) -> bool:
	return p.any == ["water"]


static func count_part(p: Dictionary, stores_: Array[Inventory]) -> int:
	var n := 0
	for inv in stores_:
		for s in inv.stacks:
			if s.fresh > 0.05 and RecipeDef.fits(p, s.id):
				n += s.count
	return n


## The first part that is short, or an empty dictionary.
func missing(c: CraftDef, from: Array[Inventory]) -> Dictionary:
	for p in c.parts:
		if not _free(p) and count_part(p, from) < int(p.n):
			return p
	return {}


## Takes the parts of one round out of the stores, the plainest first. Returns their average quality, or -1.
func consume(c: CraftDef, from: Array[Inventory]) -> float:
	if not missing(c, from).is_empty():
		return -1.0
	var sum := 0.0
	var n := 0
	for p in c.parts:
		if _free(p):
			continue
		var left := int(p.n)
		for inv in from:
			var fitting := inv.stacks.filter(func(s: ItemStack) -> bool: return s.fresh > 0.05 and RecipeDef.fits(p, s.id))
			fitting.sort_custom(func(a: ItemStack, b: ItemStack) -> bool: return a.unit_value() < b.unit_value())
			for s: ItemStack in fitting:
				if left > 0:
					var k := mini(left, s.count)
					sum += s.quality * s.freshness_factor() * k
					n += k
					left -= k
					inv.take(s, k)
	return sum / n if n > 0 else 0.4


## Fire for one round. Burns wood or coal from the supplies when the last piece is used up.
func burn_fuel(take := true) -> bool:
	var need: float = def.get("fuel", 0.0)
	if fuel >= need:
		if take:
			fuel -= need
		return true
	for inv in stores():
		for f: String in FUEL:
			if inv.count(StringName(f)) > 0:
				if take:
					inv.remove_id(StringName(f), 1)
					fuel += FUEL[f] - need
				return true
	return false


## Quality of a finished piece. `hand` is 0..1 for how well the work was done.
func finish_quality(ingredients: float, hand: float) -> float:
	return clampf(0.06 + ingredients * 0.34 + hand * 0.5 + (level - 1) * 0.06, 0.03, 1.0)


# ---------------------------------------------------------------- orders

func add_order(craft: StringName, n: int) -> void:
	for o in queue:
		if o.id == craft:
			o.left = -1 if n < 0 else (n if o.left < 0 else o.left + n)
			return
	queue.append({id = craft, left = n, made = 0})


func move_order(i: int, by: int) -> void:
	var j := clampi(i + by, 0, queue.size() - 1)
	var o := queue[i]
	queue.remove_at(i)
	queue.insert(j, o)


## One round of an order is done.
func tick_order(craft: StringName, pieces: int) -> void:
	made += pieces
	for o: Dictionary in queue:
		if o.id == craft:
			o.made += pieces
			if o.left > 0:
				o.left -= 1
			if o.left == 0:
				queue.erase(o)
				game.book.note("%s: the order for %s is finished." % [def.title, Items.of(craft).title.to_lower()])
			return


## The first order that can start now. Leaves the reason in `note` when there is none.
func next_order(output_room := true) -> CraftDef:
	if not owned:
		note = "Not yours yet"
		return null
	if not paid:
		note = "Closed, the upkeep was not paid"
		return null
	if queue.is_empty():
		note = "No orders"
		return null
	var why := ""
	for o in queue:
		var c := WorksData.craft(id, o.id)
		if c == null or not staff_can(c):
			why = why if why != "" else "Nobody here can make %s" % Items.of(o.id).title.to_lower()
			continue
		if output_room and output.room_for(c.id) < c.makes:
			why = "No room for finished goods"
			continue
		var m := missing(c, stores())
		if not m.is_empty():
			why = why if why != "" else "Waiting for %s" % RecipeDef.part_text(m)
			continue
		if not burn_fuel(false):
			why = "Waiting for firewood or coal"
			continue
		note = ""
		return c
	note = why
	return null


# ---------------------------------------------------------------- lease and improvements

func can_lease() -> bool:
	return not owned and game.book.money >= int(def.lease) and game.book.rank() >= int(def.rank)


func lease() -> bool:
	if not can_lease():
		return false
	game.book.spend(int(def.lease))
	owned = true
	game.book.note("You took over the %s." % String(def.title).to_lower())
	return true


func upgrade_cost() -> int:
	return int(maxf(float(def.lease), 160.0) * (0.8 if level == 1 else 1.7))


## Materials for the next level: {item: n}. They come from the storeroom or the pack.
func upgrade_needs() -> Dictionary:
	return UPGRADE_NEEDS.get(level + 1, {})


func upgrade_missing() -> String:
	if level >= LEVELS:
		return "Fully built"
	if game.book.rank() < level - 1:
		return "Needs %s" % ShopBook.RANKS[level - 1].to_lower()
	for k: String in upgrade_needs():
		if game.shop.storage.count(StringName(k)) + game.pack.count(StringName(k)) < int(upgrade_needs()[k]):
			return "Needs %d x %s" % [int(upgrade_needs()[k]), Items.of(StringName(k)).title.to_lower()]
	return "" if game.book.money >= upgrade_cost() else "Not enough coins"


func upgrade() -> bool:
	if not owned or upgrade_missing() != "":
		return false
	game.book.spend(upgrade_cost())
	for k: String in upgrade_needs():
		var left := int(upgrade_needs()[k])
		for inv: Inventory in [game.shop.storage, game.pack]:
			var n := mini(left, inv.count(StringName(k)))
			inv.remove_id(StringName(k), n)
			left -= n
	set_level(level + 1)
	return true


func to_dict() -> Dictionary:
	var d := {owned = owned, level = level, paid = paid, fuel = fuel, made = made, queue = queue.map(func(o: Dictionary) -> Dictionary: return {id = String(o.id), left = o.left, made = o.made})}
	if id != "kitchen":
		d.input = input.to_dict()
		d.output = output.to_dict()
	if is_farm():
		d.beds = beds.map(func(b: GardenBed) -> Dictionary: return b.to_dict())
	return d


func from_dict(d: Dictionary) -> void:
	owned = d.get("owned", owned)
	set_level(int(d.get("level", 1)))
	paid = d.get("paid", true)
	fuel = d.get("fuel", 0.0)
	made = int(d.get("made", 0))
	queue.clear()
	for o: Dictionary in d.get("queue", []):
		if WorksData.craft(id, StringName(o.id)):
			queue.append({id = StringName(o.id), left = int(o.left), made = int(o.made)})
	if id != "kitchen":
		input.from_dict(d.get("input", {}))
		output.from_dict(d.get("output", {}))
	var list: Array = d.get("beds", [])
	for i in mini(list.size(), beds.size()):
		beds[i].from_dict(list[i])
