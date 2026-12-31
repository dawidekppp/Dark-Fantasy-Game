class_name Furnishing
extends RefCounted
## What stands inside the shop and which rooms it has. Every piece can be moved, turned by quarters, put away and set up
## again. Checks that people still get to the counter and to every shelf. Shop builds the pieces, FurnishView moves them.

## id, kind, x, z, quarter turns, floor
const HUT := [["counter", "counter_small", 1.35, 0.6, 0, 0], ["shelf_a", "shelf", -2.15, 2.55, 1, 0], ["shelf_d", "shelf", -2.15, 0.3, 1, 0], ["pantry", "pantry", 2.13, 2.55, 3, 0], ["rack", "rack", -1.2, -1.6, 0, 0],
	["bed", "bed", 1.3, -1.4, 1, 0], ["stool_1", "stool", 2.17, -0.55, 0, 0]]
const HOUSE := [["counter", "counter", 3.35, 0.3, 0, 0], ["shelf_a", "shelf", -4.9, 2.55, 1, 0], ["shelf_d", "shelf", -2.6, -1.09, 0, 0], ["table", "table", -1.9, 1.5, 0, 0], ["bench", "bench", 2.7, 3.5, 0, 0], ["barrel_1", "barrel", -1.15, 3.3, 0, 0],
	["pantry", "pantry", 0.75, -5.27, 0, 0], ["rack", "rack", 4.83, -4.3, 3, 0], ["cold", "cold", 4.75, -2.2, 3, 0], ["stool_1", "stool", 4.88, -1.08, 0, 0], ["rug_1", "rug", 0.1, 1.9, 0, 0]]
const HOUSE_BED := [["bed", "bed", 2.55, -4.5, 0, 0]]
const UPPER := [["bed", "bed", -4.4, -4.4, 0, 1], ["rack_2", "rack", 4.78, -0.6, 3, 1], ["rack_3", "rack", 4.78, 2.2, 3, 1], ["wardrobe_1", "wardrobe", -2.6, -5.15, 0, 1], ["bookshelf_1", "bookshelf", -4.85, -1.4, 1, 1], ["rug_2", "rug_red", -1.7, 0.9, 0, 1],
	["table_1", "table_round", -1.7, 1.0, 0, 1], ["chair_1", "chair", -2.7, 1.2, 1, 1], ["chair_2", "chair", -0.7, 0.7, 3, 1], ["chest_1", "chest", 0.4, -5.15, 0, 1], ["candle_1", "candelabra", -4.7, 3.2, 0, 1]]
## Shelves that earlier versions sold as an improvement.
const OLD := {shelf_b = ["shelf_b", "shelf", -4.9, 0.1, 1, 0], shelf_c = ["shelf_c", "shelf", 4.9, 2.6, 3, 0]}

static var _kinds := {}

var game: Gameplay
var tier := 0
var rooms: Array[String] = []             ## north, west
var pieces: Array[Dictionary] = []        ## {id, kind, x, z, turn, floor}
var spare: Dictionary[String, int] = {}   ## Put away, kind -> number.
var _next := 1


static func kinds() -> Dictionary:
	if _kinds.is_empty():
		_kinds = JSON.parse_string(FileAccess.get_file_as_string("res://data/shop/furniture.json"))
	return _kinds


## Width, depth and height before turning.
static func size_of(kind: String) -> Vector3:
	var d: Dictionary = kinds()[kind]
	if not d.has("size"):
		var b := Structure.box_of(d.town)
		d.size = [b.size.x, b.size.z, b.size.y]
	return Vector3(d.size[0], d.size[2], d.size[1])


static func rect(p: Dictionary) -> Rect2:
	var s := size_of(p.kind)
	var flat := Vector2(s.z, s.x) if int(p.turn) % 2 == 1 else Vector2(s.x, s.z)
	return Rect2(Vector2(p.x, p.z) - flat * 0.5, flat)


static func front(p: Dictionary) -> Vector2:
	return Vector2(0, 1).rotated(-int(p.turn) * PI / 2)


static func start(size_of_shop: int) -> Array[Dictionary]:
	var list: Array = HUT if size_of_shop == 0 else HOUSE + (HOUSE_BED if size_of_shop == 1 else UPPER)
	var out: Array[Dictionary] = []
	for e: Array in list:
		out.append(_piece(e))
	return out


static func _piece(e: Array) -> Dictionary:
	return {id = e[0], kind = e[1], x = e[2], z = e[3], turn = e[4], floor = e[5]}


func setup(g: Gameplay) -> void:
	game = g
	tier = g.book.tier
	pieces = start(tier)


func find(id: String) -> Dictionary:
	for p in pieces:
		if p.id == id:
			return p
	return {}


func first(kind: String) -> Dictionary:
	for p in pieces:
		if p.kind == kind or (kind == "counter" and p.kind == "counter_small"):
			return p
	return {}


func amount(kind: String) -> int:
	return pieces.filter(func(p: Dictionary) -> bool: return p.kind == kind).size()


func litres() -> float:
	return pieces.reduce(func(a: float, p: Dictionary) -> float: return a + float(kinds()[p.kind].get("litres", 0)), 0.0)


func charm() -> float:
	return minf(pieces.reduce(func(a: float, p: Dictionary) -> float: return a + float(kinds()[p.kind].get("charm", 0)), 0.0), 16.0)


# ---------------------------------------------------------------- placing

## Why a piece cannot stand like this, or "". `p` may be one of `pieces` with a new position.
func blocked(p: Dictionary) -> String:
	var r := rect(p)
	var d: Dictionary = kinds()[p.kind]
	if d.get("use", false) and int(p.floor) == 1 and p.kind != "rack":
		return "Customers and cooks stay downstairs"
	var plan := layout_with(p)
	var inside := false
	for room: Rect2 in plan.rooms_of(int(p.floor)).values():
		inside = inside or room.grow(0.03).encloses(r)
	if not inside:
		return "Not inside a room"
	for way: Rect2 in plan.ways_of(int(p.floor)):
		if not d.has("flat") and way.intersects(r):
			return "In the way of a door"
	for q in pieces:
		if q.id != p.id and int(q.floor) == int(p.floor) and kinds()[q.kind].has("flat") == d.has("flat") and rect(q).grow(-0.01).intersects(r):
			return "In the way: %s" % String(kinds()[q.kind].title).to_lower()
	if int(p.floor) == 0 and not d.has("flat"):
		for s in plan.fixed:
			if s.intersects(r):
				return "The kitchen stands here"
	if int(p.floor) == 1 or d.has("flat"):
		return ""
	return _unreachable(plan)


## Everything people use has to be reachable from the door.
func _unreachable(plan: ShopLayout) -> String:
	plan.build()
	for p in plan.pieces:
		if int(p.floor) == 1 or not kinds()[p.kind].get("use", false):
			continue
		var name_of := String(kinds()[p.kind].title).to_lower()
		if not plan.reaches(plan.stand_of(p)):
			return "Nobody could get to the %s" % name_of
		if p.kind.begins_with("counter") and not plan.reaches(plan.behind(p)):
			return "You could not get behind the counter"
	return ""


func layout_with(p := {}) -> ShopLayout:
	var l := ShopLayout.new(tier, rooms)
	l.with_kitchen(game.shop.kitchen.stage == "shop")
	for q in pieces:
		if p.is_empty() or q.id != p.id:
			l.pieces.append(q)
	if not p.is_empty():
		l.pieces.append(p)
	return l


func price(kind: String) -> Dictionary:
	var d: Dictionary = kinds()[kind]
	return {coins = int(d.get("coins", 0)), planks = int(d.get("planks", 0))}


## Why no further one can be had, or "".
func problem(kind: String) -> String:
	if spare.get(kind, 0) > 0:
		return ""
	var d: Dictionary = kinds()[kind]
	if d.has("one") and amount(kind) > 0:
		return "You have it already"
	if not d.has("coins"):
		return "Not for sale"
	if game.book.rank() < int(d.get("rank", 0)):
		return "Needs %s" % ShopBook.RANKS[int(d.rank)].to_lower()
	if game.book.money < int(d.coins):
		return "Needs %d coins" % int(d.coins)
	if game.property.count(&"plank") < int(d.get("planks", 0)):
		return "Needs %d sawn planks" % int(d.planks)
	return ""


## Sets up a new piece, from the store if one waits there. Returns "" or what is wrong.
func add(kind: String, at: Vector2, turn: int, level: int) -> String:
	var p := {id = "", kind = kind, x = at.x, z = at.y, turn = turn, floor = level}
	var why := problem(kind)
	if why == "":
		why = blocked(p)
	if why != "":
		return why
	if spare.get(kind, 0) > 0:
		spare[kind] -= 1
	else:
		var cost := price(kind)
		game.book.spend(cost.coins)
		if cost.planks > 0:
			game.property.take(&"plank", cost.planks)
	p.id = _new_id(kind)
	pieces.append(p)
	return ""


func _new_id(kind: String) -> String:
	while true:
		var id := "%s_n%d" % [kind, _next]
		_next += 1
		if find(id).is_empty():
			return id
	return ""


func move(p: Dictionary, at: Vector2, turn: int, level: int) -> String:
	var q := p.duplicate()
	q.merge({x = at.x, z = at.y, turn = turn, floor = level}, true)
	var why := blocked(q)
	if why == "":
		p.merge(q, true)
	return why


## Why it has to stay, or "".
func keep_reason(p: Dictionary) -> String:
	var d: Dictionary = kinds()[p.kind]
	if d.has("one") and not p.kind in ["cold", "workbench", "stove"]:
		return "The shop needs it"
	if d.has("sells") and pieces.filter(func(q: Dictionary) -> bool: return kinds()[q.kind].has("sells")).size() < 2:
		return "The last shelf stays"
	if p.kind == "rack" and game.shop.storage.bulk() > game.shop.storage.max_bulk - float(d.litres):
		return "Too much is stored on it"
	if d.has("own") and game.shop.stores.has(p.id) and not game.shop.stores[p.id].stacks.is_empty():
		return "Empty it first"
	if p.kind == "stove" and game.shop.kitchen.vessels.stove_pot.count() + game.shop.kitchen.vessels.stove_pan.count() > 0:
		return "Something is cooking on it"
	if p.kind == "cold" and not game.shop.cold.stacks.is_empty():
		return "Empty it first"
	return ""


func put_away(p: Dictionary) -> bool:
	if keep_reason(p) != "":
		return false
	pieces.erase(p)
	spare[p.kind] = spare.get(p.kind, 0) + 1
	return true


# ---------------------------------------------------------------- growing

## A free place along the walls, rooms in the given order. Empty if there is none.
func _place_for(kind: String, among: Array[Rect2], level := 0) -> Dictionary:
	var s := size_of(kind)
	for room in among:
		for turn: int in [0, 1, 3, 2]:
			var half := (Vector2(s.z, s.x) if turn % 2 == 1 else Vector2(s.x, s.z)) * 0.5
			var a := room.position + half + Vector2(0.02, 0.02)
			var b := room.end - half - Vector2(0.02, 0.02)
			var along := a.x if turn % 2 == 0 else a.y
			var last := b.x if turn % 2 == 0 else b.y
			while along <= last + 0.001:
				var at: Vector2 = [Vector2(along, a.y), Vector2(a.x, along), Vector2(along, b.y), Vector2(b.x, along)][turn]
				var p := {id = "?", kind = kind, x = at.x, z = at.y, turn = turn, floor = level}
				if blocked(p) == "":
					return p
				along += 0.2
	return {}


## Opens a new room. What stood in front of the new doorway moves into it.
func add_room(name_id: String) -> void:
	if name_id in rooms:
		return
	rooms.append(name_id)
	_clear_ways([ShopLayout.new(tier, rooms).rooms_of(0)[name_id]])


func _clear_ways(first_try: Array) -> void:
	var plan := ShopLayout.new(tier, rooms)
	var moved: Array[Dictionary] = []
	for p in pieces.duplicate():
		if int(p.floor) == 0 and not kinds()[p.kind].has("flat") and plan.ways_of(0).any(func(w: Rect2) -> bool: return w.intersects(rect(p))):
			pieces.erase(p)
			moved.append(p)
	var where: Array[Rect2] = []
	where.assign(first_try + plan.rooms_of(0).values())
	for p in moved:
		var q := _place_for(p.kind, where)
		if q.is_empty():
			spare[p.kind] = spare.get(p.kind, 0) + 1
		else:
			p.merge({x = q.x, z = q.z, turn = q.turn}, true)
			pieces.append(p)


## The building was replaced by a larger one: its own furniture stands in it, and what the player had bought besides
## is set up along the walls, or waits to be placed.
func grow(new_tier: int) -> void:
	if new_tier == tier:
		return
	var had := pieces
	var before := start(tier).map(func(p: Dictionary) -> String: return p.id)
	tier = new_tier
	pieces = start(tier)
	_clear_ways([])
	for p in had:
		if p.id in before or not find(p.id).is_empty():
			continue
		var order: Array[Rect2] = []
		order.assign(ShopLayout.new(tier, rooms).rooms_of(0).values())
		var q := _place_for(p.kind, order)
		if q.is_empty():
			spare[p.kind] = spare.get(p.kind, 0) + 1
		else:
			q.id = p.id
			pieces.append(q)


func to_dict() -> Dictionary:
	return {tier = tier, rooms = rooms.duplicate(), pieces = pieces.duplicate(true), spare = spare.duplicate(), next = _next}


func from_dict(d: Dictionary) -> void:
	tier = game.book.tier
	rooms.assign(d.get("rooms", []))
	_next = int(d.get("next", 1))
	spare.clear()
	for k: String in d.get("spare", {}):
		if kinds().has(k):
			spare[k] = int(d.spare[k])
	if d.has("pieces") and int(d.get("tier", tier)) == tier:
		pieces.clear()
		for p: Dictionary in d.pieces:
			if kinds().has(p.kind):
				pieces.append({id = p.id, kind = p.kind, x = float(p.x), z = float(p.z), turn = int(p.turn), floor = int(p.floor)})
		return
	pieces = start(tier)
	for id: String in OLD:   # Bought before furniture could be placed.
		if game.book.has(StringName(id)):
			var p := _piece(OLD[id])
			if tier > 0 and blocked(p) == "":
				pieces.append(p)
			else:
				spare.shelf = spare.get("shelf", 0) + 1
