class_name Property
extends Node3D
## Everything the player has built on their land: where it stands, what it costs, what it brings. Structure shows one
## building, BuildView is the window for placing them, Lumber fells the trees.

signal changed

const LAND: Array[float] = [31.0, 45.0, 60.0]      ## Usable land around the yard, and what clearing more of it costs.
const LAND_COST: Array[int] = [0, 220, 680]
const LAND_RANK: Array[int] = [0, 0, 1]
const CENTRE := Vector2(0, -7)
const REFUND := 0.5
## Kept free: x, z, width, depth in the yard. The first is the ground the shop may grow over.
const RESERVED: Array[Rect2] = [Rect2(-6.8, -26.0, 14.2, 14.2), Rect2(-1.6, -12.5, 3.2, 25.0), Rect2(5.2, 6.6, 2.0, 2.0), Rect2(-7.6, 6.2, 3.2, 2.2), Rect2(7.0, -12.0, 2.4, 2.0), Rect2(-11.0, -10.5, 3.0, 3.0), Rect2(8.4, -18.0, 2.6, 2.6)]
const CAMP := Rect2(-10.3, -18.4, 5.2, 4.0)        ## The first kitchen, as long as it is there.

static var _catalogue := {}

var game: Gameplay
var all: Array[Structure] = []
var yard := Inventory.new("Building yard", 1500.0)  ## Timber and other material for building.
var land := 0
var _next := 1
var _pile: Node3D


static func catalogue() -> Dictionary:
	if _catalogue.is_empty():
		_catalogue = DataFiles.read("res://data/home/buildings.json")
	return _catalogue


func setup(g: Gameplay) -> void:
	game = g
	yard.changed.connect(_show_pile)
	_fixtures()


## What the player can use in the bare yard.
func _fixtures() -> void:
	var spot := func(p: Vector2, size: Vector3, what: Callable, does: Callable) -> Hotspot:
		return Hotspot.make(self, size, HomeYard.to_world(game.world.data, p) + Vector3(0, size.y * 0.5, 0), what, does)
	spot.call(HomeYard.SIGN, Vector3(1.6, 2.6, 0.8), func() -> String: return "WYRUSZ   choose an expedition", func() -> void: game.ui.open_expeditions())
	spot.call(HomeYard.BOARD, Vector3(2.4, 2.4, 0.9), func() -> String: return "Read the notice board   %d notes" % game.contracts.offers.size(), func() -> void: game.ui.open_board())
	spot.call(HomeYard.PLANS, Vector3(1.4, 1.9, 0.6), func() -> String: return "Plan and build on your land", func() -> void: game.ui.open_build())
	spot.call(PILE, Vector3(3.2, 1.2, 1.8), func() -> String: return "Building yard   %d / %d l" % [ceili(yard.bulk()), yard.max_bulk], func() -> void: game.ui.open_transfer(yard))
	spot.call(HomeYard.WELL, Vector3(1.8, 1.6, 1.8), func() -> String: return "Draw water", func() -> void:
		game.sound(&"splash", HomeYard.to_world(game.world.data, HomeYard.WELL))
		game.shop.kitchen.scoop())
	var block: Hotspot = spot.call(HomeYard.BLOCK, Vector3(1.4, 1.2, 1.4), func() -> String: return "Split a log into firewood   %d logs" % count(&"log") if count(&"log") > 0 else "Chopping block   you need a log", _split)
	block.hold = 1.3
	block.repeat = true
	block.tool = "hammer"


const PILE := Vector2(12.6, -11.5)


func _split() -> void:
	if not take(&"log", 1):
		return
	game.sound(&"chop", HomeYard.to_world(game.world.data, HomeYard.BLOCK))
	var s := ItemStack.make(&"firewood", 3, 0.45)
	game.ui.notice("Split firewood x3", &"firewood")
	game.shop.storage.add(s)
	if s.count > 0:
		yard.add(s)


func _show_pile() -> void:
	if _pile:
		_pile.queue_free()
	_pile = Node3D.new()
	add_child(_pile)
	var at := HomeYard.to_world(game.world.data, PILE)
	var wood := yard.count(&"log") + yard.count(&"plank") / 2
	for i in mini(ceili(wood / 8.0), 3):
		ModelSpawner.spawn(_pile, &"lumber", Transform3D(Basis(Vector3.UP, 0.06 * i), at + Vector3(0, 0, -0.9 + i * 1.0)), 120.0)
	if yard.count(&"clay") + yard.count(&"nails") + yard.count(&"reed_bundle") > 0:
		ModelSpawner.spawn(_pile, &"crate_a", Transform3D(Basis(Vector3.UP, 0.3), at + Vector3(2.4, 0, 0.3)), 90.0)


# ---------------------------------------------------------------- materials

func _stores() -> Array[Inventory]:
	return ([yard, game.shop.storage] as Array[Inventory]) + (game.shop.stores.values() as Array[Inventory]) + ([game.shop.delivery, game.pack] as Array[Inventory])


func count(id: StringName) -> int:
	return _stores().reduce(func(a: int, i: Inventory) -> int: return a + i.count(id), 0)


func take(id: StringName, n: int) -> bool:
	if count(id) < n:
		return false
	for i in _stores():
		var k := mini(n, i.count(id))
		if k > 0:
			i.remove_id(id, k)
			n -= k
	return true


# ---------------------------------------------------------------- what there is

func find(kind: String) -> Structure:
	for s in all:
		if s.kind == kind and s.is_finished():
			return s
	return null


## The building in which a workplace of works.json lives.
func of_works(works: String) -> Structure:
	for s in all:
		if s.def.get("works", "") == works and s.is_finished():
			return s
	return null


func amount(kind: String) -> int:
	return all.filter(func(s: Structure) -> bool: return s.kind == kind).size()


func has(effect: String) -> bool:
	if effect == "lamps":
		return all.filter(func(s: Structure) -> bool: return s.kind == "lamp_post" and s.is_finished()).size() >= 4
	return all.any(func(s: Structure) -> bool: return s.is_finished() and s.def.get("effect", "") == effect)


## Level of the best building with an effect, 0 when there is none.
func level_of(effect: String) -> int:
	return all.reduce(func(n: int, s: Structure) -> int: return maxi(n, s.level) if s.is_finished() and s.def.get("effect", "") == effect else n, 0)


func built_count() -> int:
	return all.filter(func(s: Structure) -> bool: return s.is_finished() and s.def.cat != "Decoration").size() + (game.shop.furnishing.rooms.size() if game else 0)


func _sum(key: String) -> float:
	return all.reduce(func(a: float, s: Structure) -> float: return a + (s.gives(key) if s.is_finished() else 0.0), 0.0)


func beds() -> int:
	return int(_sum("beds")) + (2 if game.book.tier == 2 else 0)


func storage() -> float:
	return _sum("storage")


## How pleasant the place looks from the road, 0..1.
func charm() -> float:
	return 1.0 - exp(-(_sum("charm") + built_count() * 1.2 + game.book.tier * 6.0 + game.shop.furnishing.charm()) / 32.0)


## How lively it sounds.
func bustle(p: Vector3) -> float:
	var people := game.production.staff().size() + game.world.townsfolk.around()
	return clampf((people - 2) / 10.0, 0.0, 1.0) * smoothstep(80.0, 35.0, p.distance_to(game.world.data.settlement))


func sites() -> Array[Structure]:
	return all.filter(func(s: Structure) -> bool: return not s.is_finished())


# ---------------------------------------------------------------- placing

## Why this cannot be bought now, or "".
func problem(kind: String) -> String:
	var d: Dictionary = catalogue()[kind]
	if d.has("shop") and (game.book.tier >= int(d.shop) or amount(kind) > 0):
		return "Already built" if game.book.tier >= int(d.shop) else "Work is under way"
	if d.has("shop") and game.book.tier < int(d.shop) - 1:
		return "Needs the timber-framed shop first"
	if d.has("room"):
		if d.room in game.shop.furnishing.rooms:
			return "Already built"
		if game.book.tier < int(d.get("tier", 0)):
			return "Needs the timber-framed shop first"
	if d.has("shop") or d.has("room"):   # A larger house pushes its rooms outwards.
		for r: String in ([d.room] if d.has("room") else game.shop.furnishing.rooms):
			var why := _room_blocked(r, int(d.get("shop", game.book.tier)))
			if why != "":
				return why
	if amount(kind) >= int(d.max):
		return "You have it already" if int(d.max) == 1 else "No more than %d" % int(d.max)
	if game.book.rank() < int(d.rank):
		return "Needs %s" % ShopBook.RANKS[int(d.rank)].to_lower()
	if game.book.money < int(d.coins):
		return "Needs %d coins" % int(d.coins)
	for k: String in d.goods:
		if count(StringName(k)) < int(d.goods[k]):
			return "Needs %d x %s" % [int(d.goods[k]), Items.of(StringName(k)).title.to_lower()]
	return ""


func _room_place(room: String, tier: int) -> Transform3D:
	return game.shop.global_transform * ShopLayout.annex_place(room, tier)


func _room_corners(room: String, tier: int) -> PackedVector2Array:
	var t := _room_place(room, tier)
	return corners(Rect2(-2.6, 0.3, 5.2, 4.4), Vector2(t.origin.x, t.origin.z), t.basis.get_euler().y)


## What stands where a room would be, or "".
func _room_blocked(room: String, tier: int) -> String:
	for s in all:
		if not s.def.has("shop") and not s.def.has("room") and _overlap(_room_corners(room, tier), corners(s.outline_here(), Vector2(s.position.x, s.position.z), s.rotation.y)):
			return "In the way: %s" % String(s.def.title).to_lower()
	return ""


## Corners of an outline at a place, in world x/z.
static func corners(r: Rect2, at: Vector2, yaw: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for c: Vector2 in [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]:
		out.append(at + c.rotated(-yaw))
	return out


static func _overlap(a: PackedVector2Array, b: PackedVector2Array) -> bool:
	for poly: PackedVector2Array in [a, b]:
		for i in 2:
			var axis := (poly[i + 1] - poly[i]).normalized()
			var la := INF
			var ha := -INF
			var lb := INF
			var hb := -INF
			for p in a:
				la = minf(la, p.dot(axis))
				ha = maxf(ha, p.dot(axis))
			for p in b:
				lb = minf(lb, p.dot(axis))
				hb = maxf(hb, p.dot(axis))
			if ha <= lb + 0.02 or hb <= la + 0.02:
				return false
	return true


## Why this cannot stand here, or "".
func blocked(kind: String, at: Vector2, yaw: float, moving: Structure = null) -> String:
	var d: Dictionary = catalogue()[kind]
	if d.has("shop") or d.has("room"):
		return ""
	var w := game.world.data
	var small := d.has("small")
	var r := Structure.outline(kind).grow(-0.12 if small else 0.15)
	var mine := corners(r, at, yaw)
	var lo := INF
	var hi := -INF
	for p: Vector2 in Array(mine) + [at]:
		if (p - Vector2(w.settlement.x, w.settlement.z) - CENTRE).length() > LAND[land]:
			return "Outside your land"
		var y := w.height_at(p.x, p.y)
		lo = minf(lo, y)
		hi = maxf(hi, y)
		if w.water_level_at(p.x, p.y, y) > y - 0.2:
			return "Too wet"
		if w.road_distance_at(p.x, p.y) < (1.3 if small else 2.4):
			return "In the way of the road"
	if hi - lo > (0.8 if small else 1.3):
		return "Too steep"
	var free: Array[Rect2] = RESERVED.duplicate()
	free.append(Rect2(PILE - Vector2(1.9, 1.7), Vector2(5.0, 3.2)))
	if game.shop.kitchen.stage == "camp":
		free.append(CAMP)
	for q in free:
		if _overlap(mine, corners(q, Vector2(w.settlement.x, w.settlement.z), 0.0)):
			return "Too close to the shop or the yard"
	for built_on in game.shop.furnishing.rooms:
		if _overlap(mine, _room_corners(built_on, game.book.tier)):
			return "Too close to the shop or the yard"
	for s in all:
		if s != moving and not s.def.has("shop") and _overlap(mine, corners(s.outline_here().grow(-0.12 if s.def.has("small") else 0.15), Vector2(s.position.x, s.position.z), s.rotation.y)):
			return "In the way: %s" % String(s.def.title).to_lower()
	return ""


## Pays for a building and marks it out. Returns the new site, or null.
func place(kind: String, at: Vector2, yaw: float) -> Structure:
	if problem(kind) != "" or blocked(kind, at, yaw) != "":
		return null
	var d: Dictionary = catalogue()[kind]
	if d.has("shop"):
		at = Vector2(game.shop.position.x, game.shop.position.z)
		yaw = game.shop.rotation.y
	if d.has("room"):
		var t := _room_place(d.room, game.book.tier)
		at = Vector2(t.origin.x, t.origin.z)
		yaw = t.basis.get_euler().y
	game.book.spend(int(d.coins))
	for k: String in d.goods:
		take(StringName(k), int(d.goods[k]))
	var s := _add(kind, _next, at, yaw, 0.0)
	_next += 1
	_clear_ground(s)
	game.sound(&"place", s.global_position)
	game.count("placed")
	changed.emit()
	return s


func _add(kind: String, n: int, at: Vector2, yaw: float, progress: float) -> Structure:
	var s := Structure.create(game, kind, n, Vector3(at.x, game.world.data.height_at(at.x, at.y), at.y), yaw, progress)
	all.append(s)
	add_child(s)
	return s


## Trees on the ground of a building are felled, the grass goes.
func _clear_ground(s: Structure) -> void:
	var r := s.outline_here().grow(1.2)
	var c := Vector2(s.position.x, s.position.z)
	var reach := r.size.length() * 0.5 + 2.0
	var logs := 0
	if not s.def.has("shop"):
		for t in game.lumber.trees_near(c, reach):
			if r.has_point((Vector2(t.at.x, t.at.z) - c).rotated(s.rotation.y)):
				game.world.changes.remove_slot(t.chunk, t.slot)
				logs += 3
	if logs > 0:
		yard.add(ItemStack.make(&"log", logs, 0.45))
		game.ui.notice("Felled log x%d, to the building yard" % logs, &"log")
	game.world.vegetation.redo(c, reach)


func move(s: Structure, at: Vector2, yaw: float) -> bool:
	if s.def.has("shop") or s.def.has("room") or blocked(s.kind, at, yaw, s) != "":
		return false
	var old := Vector2(s.position.x, s.position.z)
	_let_go(s)
	remove_child(s)
	s.position = Vector3(at.x, game.world.data.height_at(at.x, at.y), at.y)
	s.rotation.y = yaw
	add_child(s)
	_clear_ground(s)
	game.world.vegetation.redo(old, 14.0)
	_take_up(s)
	game.sound(&"place", s.global_position)
	changed.emit()
	return true


## Why it cannot be taken down, or "".
func keep_reason(s: Structure) -> String:
	if s.def.has("works") and s.is_finished() and not game.production.crew_of(s.def.works).is_empty():
		return "People work here"
	if s.def.has("beds") and s.is_finished() and game.production.staff().size() > beds() - int(s.gives("beds")):
		return "People live here"
	if s.def.has("shop") and s.is_finished():
		return "The shop stays"
	return ""


func refund(s: Structure) -> Dictionary:
	var back := {coins = int(int(s.def.coins) * (REFUND if s.is_finished() else 1.0)), goods = {}}
	for k: String in s.def.goods:
		var n := int(int(s.def.goods[k]) * (REFUND if s.done > 0.0 else 1.0))
		if n > 0:
			back.goods[k] = n
	return back


func tear_down(s: Structure) -> bool:
	if keep_reason(s) != "":
		return false
	var back := refund(s)
	game.earn(back.coins)
	for k: String in back.goods:
		_into_yard(ItemStack.make(StringName(k), back.goods[k], 0.45))
	if s.def.has("works") and s.is_finished():   # Goods are carried out first.
		var p := game.production.works[s.def.works]
		for inv: Inventory in [p.input, p.output]:
			for g: ItemStack in inv.stacks.duplicate():
				_into_yard(inv.take(g, g.count))
		p.owned = false
	_let_go(s)
	all.erase(s)
	var at := Vector2(s.position.x, s.position.z)
	remove_child(s)
	s.queue_free()
	_after_change(s)
	game.world.vegetation.redo(at, 14.0)
	changed.emit()
	return true


func _into_yard(s: ItemStack) -> void:
	yard.add(s)
	if s.count > 0:
		game.shop.delivery.add(s)


## Called by a structure when the last step of the work is done.
func finished(s: Structure) -> void:
	game.count("built")
	if s.def.has("shop"):
		await _new_shop(s)
		return
	if s.def.has("room"):
		await _new_room(s)
		return
	_take_up(s)
	if not s.def.has("small"):
		game.world.hud.announce(s.def.title, "Finished")
	changed.emit()


## What a finished building does for the business, and what ends when it goes.
func _take_up(s: Structure) -> void:
	if not s.is_finished():
		return
	if s.def.has("works"):
		game.production.works[s.def.works].owned = true
		game.sites.attach(s.def.works)
	_after_change(s)


func _let_go(s: Structure) -> void:
	if s.def.has("works") and s.is_finished():
		game.sites.detach(s.def.works)


func _after_change(s: Structure) -> void:
	if s.kind == "cookhouse":
		game.shop.rebuild()
	else:
		game.shop.apply_upgrades()
	game.production.changed.emit()


## The hut comes down and the house stands in its place. Everything inside is carried over.
func _new_shop(s: Structure) -> void:
	var w := game.world
	w.player.controls_enabled = false
	game.ui.close()
	w.player.controls_enabled = false
	await w.hud.fade(1.0, 0.8, "The old walls come down")
	var title: String = s.def.title
	game.book.tier = int(s.def.shop)
	all.erase(s)
	s.queue_free()
	game.shop.rebuild()
	w.player.teleport(game.shop.to_global(Vector3(0.6, 0.3, 11.5)), game.shop.rotation.y + PI)
	w.rig.yaw = game.shop.rotation.y
	w.rig.snap()
	w.vegetation.redo(Vector2(game.shop.position.x, game.shop.position.z), 12.0)
	await get_tree().create_timer(0.5).timeout
	await w.hud.fade(0.0, 1.2, "")
	w.player.controls_enabled = true
	w.hud.announce(title, "Your shop has grown")
	changed.emit()
	w.save_game(false)


## The wall is opened and the room belongs to the shop.
func _new_room(s: Structure) -> void:
	var title: String = s.def.title
	var room: String = s.def.room
	all.erase(s)
	s.queue_free()
	await game.world.hud.fade(1.0, 0.5, "The wall is opened")
	game.shop.furnishing.add_room(room)
	game.shop.refurnish()
	await get_tree().create_timer(0.3).timeout
	await game.world.hud.fade(0.0, 0.8, "")
	game.world.hud.announce(title, "Press %s inside to furnish it" % Settings.key_name("build"))


# ---------------------------------------------------------------- land

func land_problem() -> String:
	if land >= LAND.size() - 1:
		return "All the level ground is yours"
	if game.book.rank() < LAND_RANK[land + 1]:
		return "Needs %s" % ShopBook.RANKS[LAND_RANK[land + 1]].to_lower()
	return "" if game.book.money >= LAND_COST[land + 1] else "Needs %d coins" % LAND_COST[land + 1]


func buy_land() -> bool:
	if land_problem() != "":
		return false
	land += 1
	game.book.spend(LAND_COST[land])
	changed.emit()
	return true


# ---------------------------------------------------------------- time and saving

func _process(_delta: float) -> void:
	var until := Time.get_ticks_usec() + (30000 if JobQueue.hurry else 2500)
	for s in all:
		if Time.get_ticks_usec() > until:
			return
		while s.work(until) and Time.get_ticks_usec() < until:
			pass


func is_settled() -> bool:
	return not all.any(func(s: Structure) -> bool: return s._builder != null)


func morning(_day: int) -> void:
	var combs := 0
	for s in all:
		if s.is_finished() and s.def.has("honey") and game.rng.randf() < 0.7:
			combs += 1
	if combs > 0:
		game.shop.storage.add(ItemStack.make(&"honeycomb", combs, 0.55))
		game.book.note("The bees left %d combs of honey." % combs)


func to_dict() -> Dictionary:
	return {all = all.map(func(s: Structure) -> Dictionary: return s.to_dict()), yard = yard.to_dict(), land = land, next = _next}


func from_dict(d: Dictionary) -> void:
	land = clampi(int(d.get("land", 0)), 0, LAND.size() - 1)
	_next = int(d.get("next", 1))
	yard.from_dict(d.get("yard", {}))
	_show_pile()
	for e: Dictionary in d.get("all", []):
		if catalogue().has(e.kind):
			var s := _add(e.kind, int(e.id), Vector2(e.x, e.z), e.yaw, e.done)
			s.level = clampi(int(e.get("level", 1)), 1, Structure.LEVELS)
			if s.is_finished() and s.shown_level() > 1:
				s._put_up()
			if s.is_finished() and s.def.has("works"):
				game.production.works[s.def.works].owned = true
				game.sites.attach(s.def.works)
