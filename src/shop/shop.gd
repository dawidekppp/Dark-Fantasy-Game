class_name Shop
extends Node3D
## The player's shop as a place: building, furniture, storage, doors and lights. Rules live in ShopBook,
## customers in CustomerFlow, cooking in Kitchen. Stays in memory for the whole game.

const UPPER := 3.46                ## Floor of the upper storey.
const M := "res://assets/models/shop/"
const SUPPLIES := {   ## Goods the carrier brings overnight, with the price factor.
	flour = 1.1, grain = 1.1, milk = 1.2, butter = 1.2, egg = 1.2, salt = 1.15, pepper = 1.25, carrot = 1.15, turnip = 1.15, cabbage = 1.15, apple = 1.2, rabbit_meat = 1.35, boar_meat = 1.35, trout = 1.35,
	firewood = 1.2, candle = 0.85, rope = 0.85, lantern_oil = 0.85, bandage = 0.85, knife = 0.85, blanket = 0.85,
	iron_ore = 1.25, coal = 1.3, log = 1.5, plank = 1.6, clay = 1.5, flax = 1.3, hide = 1.35, tallow = 1.3, reed_bundle = 1.4, nails = 1.3, honeycomb = 1.4, yarrow = 1.5,
}

var game: Gameplay
var fixtures: Array[ShelfFixture] = []
var storage := Inventory.new("Storeroom", 400.0)
var pantry := Inventory.new("Pantry", 220.0)
var stores: Dictionary[String, Inventory] = {}   ## Chests and cabinets with their own contents, by piece.
var cold := Inventory.new("Cold chest", 150.0, 0.33)
var delivery := Inventory.new("Delivery crate", 9999.0)
var ordered: Dictionary[StringName, int] = {}
var layout := ShopLayout.new()
var furnishing := Furnishing.new()
var kitchen := Kitchen.new()
var customers := CustomerFlow.new()
var door_open := 0.0

var _door: Node3D
var _door_wanted := false
var _signs: Array[Node3D] = []
var _lamps: Array[OmniLight3D] = []
var _house: Node3D                 ## Everything that belongs to the building; made anew when the shop grows.
var _dressing: Node3D              ## Hidden when the player is far away.
var _sleeping := false
var bench_node: Node3D                 ## The workbench, when there is one.
var _probes: Array[ReflectionProbe] = []


func setup(g: Gameplay) -> void:
	game = g
	pantry.keeps = "food"
	cold.keeps = "food"
	var w := g.world.data
	var v := Vector2(0, -19).rotated(-w.settlement_rot)
	var x := w.settlement.x + v.x
	var z := w.settlement.z + v.y
	position = Vector3(x, w.height_at(x, z), z)
	rotation.y = w.settlement_rot
	furnishing.setup(g)
	add_child(kitchen)
	kitchen.setup(self)
	add_child(customers)
	customers.setup(self)
	game.book.changed.connect(func() -> void:
		for s in fixtures:
			s.update_tags())
	rebuild()


## Puts up the house for the present size of the shop, with its rooms and furniture. Goods stay on their shelves; what
## stood on a shelf that is gone goes to the storeroom.
func rebuild() -> void:
	var goods := {}
	for f in fixtures:
		goods[f.id] = f.to_dict()
	if _house:
		customers.clear()
		remove_child(_house)
		_house.queue_free()
		Footprints.drop(position, 3.0)
		for n: String in ["north", "west"]:
			for t in 2:
				Footprints.drop(global_transform * ShopLayout.annex_place(n, t) * Vector3(0, 0, 2.3))
	fixtures.clear()
	_signs.clear()
	_lamps.clear()
	_probes.clear()
	furnishing.grow(game.book.tier)
	layout = ShopLayout.new(game.book.tier, furnishing.rooms)
	_house = Node3D.new()
	add_child(_house)
	_dressing = Node3D.new()
	_house.add_child(_dressing)
	kitchen.rebuild()
	_build_house()
	_build_rooms()
	_build_pieces()
	_build_storage()
	_build_decor()
	_build_lights()
	for f in fixtures:
		if goods.has(f.id):
			f.from_dict(goods[f.id])
			goods.erase(f.id)
	for left: Dictionary in goods.values():
		var f := ShelfFixture.create(game, "", "", "shelf")
		f.from_dict(left)
		for s in f.slots:
			if s:
				storage.add(s)
				if s.count > 0:
					delivery.add(s)
		f.free()
	apply_upgrades()


func _spot(size: Vector3, at: Vector3, what: Callable, does: Callable, shown: Node3D = null) -> Hotspot:
	return Hotspot.make(_house, size, at, what, does, shown)


func _model(name_id: String, p: Vector3, yaw := 0.0, parent: Node3D = null) -> Node3D:
	var n: Node3D = (load(M + name_id + ".glb") as PackedScene).instantiate()
	MaterialLibrary.apply(n)
	n.position = p
	n.rotation.y = yaw
	(parent if parent else _dressing).add_child(n)
	for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		mi.visibility_range_end = 60.0 if not name_id in ["hut", "building", "building_tall", "annex"] else 1400.0
	return n


func _build_house() -> void:
	var b: Node3D = _model(["hut", "building", "building_tall"][layout.tier], Vector3.ZERO, 0.0, _house)
	for side: String in ["north", "west"]:
		for state: String in ["open", "shut"]:
			var panel := b.find_child("%s_%s*" % [side, state], true, false)
			if panel and (state == "open") != (side in furnishing.rooms):
				panel.get_parent().remove_child(panel)
				panel.queue_free()
	var whole: MeshInstance3D = b.find_child(["hut", "building", "building_tall"][layout.tier] + "*", true, false)
	Footprints.add(global_transform, whole.mesh.get_aabb(), 0.6)
	_make_solid(b)
	var solids := StaticBody3D.new()
	_house.add_child(solids)
	# One smooth surface from the ground over steps, porch and sill into the room. The player catches on lips of 2 cm.
	var line: Array[Vector2] = [Vector2(2.7, 0.30), Vector2(3.0, 0.368), Vector2(5.9, 0.368), Vector2(6.25, 0.31), Vector2(7.3, -0.2), Vector2(2.7, -0.2)]   # z, y
	var half := 1.45
	if layout.tier == 0:
		line = [Vector2(2.7, 0.30), Vector2(3.0, 0.368), Vector2(4.8, 0.368), Vector2(5.05, 0.31), Vector2(6.0, -0.2), Vector2(2.7, -0.2)]
		half = 0.95
	_way(solids, line, 0.0, half)
	if layout.tier == 2:   # Up the outer stair, over the landing and through the door.
		var y := UPPER
		_way(solids, [Vector2(-4.8, y + 0.012), Vector2(-3.2, y + 0.012), Vector2(2.0, y / 17.0 + 0.02), Vector2(2.7, -0.15), Vector2(-3.2, -0.15 + y - 0.4), Vector2(-4.8, y - 0.3)] as Array[Vector2], 6.1, 0.58)
		_solid(solids, Vector3(1.6, 0.1, 1.06), Transform3D(Basis.IDENTITY, Vector3(5.3, y - 0.038, -4.0)))
	_door = _model("door", Vector3.ZERO, 0.0, _house).find_child("door*", true, false)
	var leaf := AnimatableBody3D.new()
	leaf.sync_to_physics = false
	leaf.collision_layer = 1 | Hotspot.LAYER
	leaf.collision_mask = 0
	_solid(leaf, Vector3(1.18, 2.15, 0.07), Transform3D(Basis.IDENTITY, Vector3(0.6, 1.08, 0)))
	_door.add_child(leaf)
	var h := _spot(Vector3(1.2, 2.1, 0.5), ShopLayout.DOOR + Vector3(0, 1.05, 0), func() -> String: return "Close the door" if _door_wanted else "Open the door", func() -> void: set_door(not _door_wanted), _door)
	h.name = "DoorSpot"
	var sign_root := _model("open_sign", Vector3(0.95, ShopLayout.F + 1.55, 4.03), 0.0, _house)
	for part: String in ["open", "shut"]:
		_signs.append(sign_root.find_child(part + "*", true, false))
	_spot(Vector3(0.55, 0.6, 0.35), Vector3(0.95, ShopLayout.F + 1.5, 4.1), _sign_prompt, func() -> void: set_open(not game.book.is_open), sign_root)
	# The same sign can be turned from inside.
	_spot(Vector3(0.5, 0.6, 0.3), Vector3(0.95, ShopLayout.F + 1.5, 3.65), _sign_prompt, func() -> void: set_open(not game.book.is_open), sign_root)


func _make_solid(n: Node3D) -> void:
	for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		var body := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		cs.shape = mi.mesh.create_trimesh_shape()
		body.add_child(cs)
		mi.add_child(body)


## The rooms that were built on, each with a lantern and a floor without edges.
func _build_rooms() -> void:
	for name_id in furnishing.rooms:
		if name_id == "west" and layout.tier == 0:
			continue
		var at := ShopLayout.annex_place(name_id, layout.tier)
		var n := _model("annex", at.origin, at.basis.get_euler().y, _house)
		_make_solid(n)
		Footprints.add(global_transform * at, AABB(Vector3(-2.5, 0, 0), Vector3(5, 1, 4.4)), 0.0)
		var ground := StaticBody3D.new()
		n.add_child(ground)
		var aside := at.affine_inverse() * Vector3(at.origin.x, 0, 1.25) if name_id == "west" else at.affine_inverse() * Vector3(0.85, 0, at.origin.z)
		_solid(ground, Vector3(4.9, 0.2, 4.3), Transform3D(Basis.IDENTITY, Vector3(0, ShopLayout.F - 0.086, 2.2)))
		_solid(ground, Vector3(1.14, 0.2, 1.0), Transform3D(Basis.IDENTITY, Vector3(aside.x, ShopLayout.F - 0.086, 0.0)))
		var mid := at * Vector3(0, 0, 2.2)
		_lamp(Vector3(mid.x, ShopLayout.F + 2.02, mid.z), 1.2, 5.5, false)
		_room_light(Vector3(mid.x, ShopLayout.F + 1.2, mid.z), Vector3(4.5, 2.5, 5.0) if name_id == "west" else Vector3(5.0, 2.5, 4.5))


## Smooth walking surface. `line` holds (z, height) around the outline.
func _way(body: StaticBody3D, line: Array[Vector2], x: float, half: float) -> void:
	var points := PackedVector3Array()
	for q in line:
		points.append(Vector3(x - half, q.y, q.x))
		points.append(Vector3(x + half, q.y, q.x))
	var way := CollisionShape3D.new()
	var hull := ConvexPolygonShape3D.new()
	hull.points = points
	way.shape = hull
	body.add_child(way)


static func _solid(body: CollisionObject3D, size: Vector3, xf: Transform3D) -> void:
	var b := BoxShape3D.new()
	b.size = size
	var cs := CollisionShape3D.new()
	cs.shape = b
	cs.transform = xf
	body.add_child(cs)


func _sign_prompt() -> String:
	return "Close the shop" if game.book.is_open else "Open the shop for customers"


func set_open(on: bool) -> void:
	game.book.is_open = on
	game.sound(&"place", to_global(Vector3(0.95, 1.9, 4)))
	_update_sign()
	game.world.hud.toast("The shop is open. Whoever passes between 7 and 20 may come in." if on else "The shop is closed.")


func _update_sign() -> void:
	_signs[0].visible = game.book.is_open
	_signs[1].visible = not game.book.is_open


func set_door(on: bool) -> void:
	if on != _door_wanted:
		_door_wanted = on
		game.sound(&"door", to_global(ShopLayout.DOOR))


## Every place inside the shop where things are kept.
func all_stores() -> Array[Inventory]:
	var out: Array[Inventory] = [storage, pantry]
	if not furnishing.first("cold").is_empty():
		out.append(cold)
	out.append_array(stores.values())
	return out


## Where the cook looks for ingredients.
func larders() -> Array[Inventory]:
	var out: Array[Inventory] = [pantry, cold]
	out.append_array(stores.values())
	return out


## Puts goods where they keep best: ingredients into a cabinet, food into the cold chest or pantry, the rest into the
## storeroom. What helps in the wild stays in the pack. Returns how many pieces found a place.
func put_away(from: Inventory) -> int:
	var moved := 0
	for s: ItemStack in from.stacks.duplicate():
		if from == game.pack and (s.def().category == &"medicine" or Tonics.does(s.id) != ""):
			continue
		var tries: Array[Inventory] = all_stores().filter(func(i: Inventory) -> bool: return i.count(s.id) > 0 and i != storage)
		if s.def().spoil_days > 0.0 and s.def().spoil_days <= 5.0 and not furnishing.first("cold").is_empty():
			tries.append(cold)
		for i in all_stores():
			if i.keeps == "ingredient":
				tries.append(i)
		if s.def().food != &"":
			tries.append(pantry)
		tries.append(storage)
		for i in tries:
			if s.count > 0 and s in from.stacks:
				moved += from.move_to(i, s, s.count)
	return moved


func _own_store(p: Dictionary, d: Dictionary) -> Inventory:
	if not stores.has(p.id):
		var i := Inventory.new(d.title, float(d.own), float(d.get("rate", 1.0)))
		i.keeps = d.get("keeps", "")
		stores[p.id] = i
	return stores[p.id]


## Chests of the same kind are told apart by number, and what was in one that is gone is carried to the storeroom.
func _sort_stores() -> void:
	var seen := {}
	for p in furnishing.pieces:
		if stores.has(p.id):
			seen[p.kind] = seen.get(p.kind, 0) + 1
			var plain: String = Furnishing.kinds()[p.kind].title
			stores[p.id].title = plain if seen[p.kind] == 1 else "%s %d" % [plain, seen[p.kind]]
	for id: String in stores.keys():
		if furnishing.find(id).is_empty():
			for s: ItemStack in stores[id].stacks.duplicate():
				stores[id].move_to(storage, s, s.count)
				if s.count > 0 and s in stores[id].stacks:
					stores[id].move_to(delivery, s, s.count)
			stores.erase(id)


## Everything that stands in the shop and can be moved: shelves, counter, stores, bed and decoration.
func _build_pieces() -> void:
	for p in furnishing.pieces:
		var d: Dictionary = Furnishing.kinds()[p.kind]
		var size := Furnishing.size_of(p.kind)
		var root: Node3D
		if d.has("sells"):
			root = ShelfFixture.create(game, p.id, d.title, p.kind)
			root.changed.connect(func() -> void: game.ui.refresh())
			fixtures.append(root)
		else:
			root = Node3D.new()
		root.position = Vector3(p.x, (ShopLayout.F if int(p.floor) == 0 else UPPER) + (0.014 if d.has("flat") else 0.0), p.z)
		root.rotation.y = int(p.turn) * PI / 2
		_dressing.add_child(root)
		if not d.has("flat"):
			_solid(_body_on(root), size, Transform3D(Basis.IDENTITY, Vector3(0, size.y * 0.5, 0)))
		if d.has("town"):
			ModelSpawner.spawn(root, StringName(d.town), Transform3D.IDENTITY, 42.0, false, true)
		elif not d.has("sells"):
			_model(d.model, Vector3.ZERO, 0.0, root)
		if d.has("light"):
			var o := OmniLight3D.new()
			o.position.y = float(d.light)
			o.light_color = Color(1.0, 0.72, 0.46)
			o.omni_range = 4.5
			o.distance_fade_enabled = true
			o.distance_fade_begin = 30.0
			o.set_meta("energy", 0.7)
			o.set_meta("extra", 1.0)
			root.add_child(o)
			_lamps.append(o)
		var whole := size + Vector3(0.1, 0.0, 0.15)
		match String(p.kind):
			"rack": _store_spot(root, storage, whole, "Open the storeroom")
			"pantry": _store_spot(root, pantry, whole, "Open the pantry")
			"cold": _store_spot(root, cold, whole + Vector3(0, 0.2, 0), "Open the cold chest")
			"bed": Hotspot.make(root, size + Vector3(0, 0.25, 0), Vector3(0, 0.4, 0), func() -> String: return "Sleep until morning", sleep, root)
			"counter", "counter_small": _desk(root, p.kind == "counter_small")
			"stove": kitchen.attach_stove(root)
			"workbench":
				bench_node = root
				Hotspot.make(root, whole + Vector3(0, 0.4, 0), Vector3(0, 0.7, 0), func() -> String: return "Work at the bench", func() -> void: game.ui.open_craft("bench"), root)
		if d.has("own"):
			_store_spot(root, _own_store(p, d), whole, "Open the %s" % String(d.title).to_lower())
	_sort_stores()


func _store_spot(root: Node3D, inv: Inventory, size: Vector3, verb: String) -> void:
	Hotspot.make(root, size, Vector3(0, size.y * 0.5, 0), func() -> String: return "%s   %d / %d l" % [verb, ceili(inv.bulk()), inv.max_bulk], func() -> void: game.ui.open_transfer(inv), root)


## Ledger, coin box and the place to serve from.
func _desk(root: Node3D, small: bool) -> void:
	var side := -0.5 if small else -0.8
	var ledger := _model("ledger", Vector3(side, 1.0, -0.06), PI, root)
	Hotspot.make(root, Vector3(0.6 if small else 0.8, 0.5, 0.75), Vector3(side, 1.15, 0), func() -> String: return "" if customers.waiting() else "Read the shop ledger", game.ui.open_ledger, ledger)
	var box := _model("coinbox", Vector3(0.3 if small else -0.05, 1.0, 0.05), 0.0, root)
	var till := Hotspot.make(root, Vector3(0.9 if small else 1.6, 0.9, 1.0), Vector3(0.35 if small else -0.05, 1.0, 0), customers.serve_prompt, customers.serve, box)
	till.name = "Till"
	_model("candle_stand", Vector3(0.67 if small else 1.1, 1.0, 0.12), 0.0, root)


func apply_upgrades() -> void:
	storage.max_bulk = [0.0, 240.0, 220.0][layout.tier] + furnishing.litres() + (250.0 if game.book.has(&"storage_2") else 0.0) + game.property.storage()
	layout.pieces = furnishing.pieces
	layout.with_kitchen(kitchen.stage == "shop")
	layout.build()
	for f in fixtures:
		f.stand = layout.stand_of(furnishing.find(f.id))
	for l in _lamps:
		l.set_meta("extra", 1.35 if game.book.has(&"fittings") else 1.0)
	_update_sign()


## Furniture was moved: everybody inside goes on their way and the inside is set up again.
func refurnish() -> void:
	rebuild()
	game.property.changed.emit()


func _build_storage() -> void:
	var y := ShopLayout.F
	var small := layout.tier == 0
	var out := crate_place()
	var crate := _model("crate_delivery", out, 0.08)
	_solid(_body_on(crate), Vector3(1.1, 0.62, 0.8), Transform3D(Basis.IDENTITY, Vector3(0, 0.31, 0)))
	_spot(Vector3(1.3, 0.9, 1.0), out + Vector3(0, 0.45, 0), func() -> String: return "" if delivery.stacks.is_empty() else "Unpack the delivery", func() -> void: game.ui.open_transfer(delivery), crate)
	var note := Vector3(2.36, y + 1.62, 0.55) if small else Vector3(3.35, y + 1.62, -1.31)
	var board := _model("order_board", note, -PI / 2 if small else 0.0)
	_spot(Vector3(0.3, 0.9, 1.1) if small else Vector3(1.1, 0.9, 0.3), note, func() -> String: return "Read the order board   %d open" % game.book.orders.size(), game.ui.open_orders, board)


## The carrier's crate stands on the porch, or beside the steps of the hut.
func crate_place() -> Vector3:
	return Vector3(-3.9, ShopLayout.F, 4.85) if layout.tier > 0 else Vector3(-1.9, 0.02, 4.75)


static func _body_on(n: Node3D) -> StaticBody3D:
	var b := StaticBody3D.new()
	n.add_child(b)
	return b


func _build_decor() -> void:
	var y := ShopLayout.F
	if layout.tier == 0:
		_model("sacks", Vector3(1.9, 0.0, 4.7), 2.0).scale = Vector3.ONE * 0.8
		_model("barrel", Vector3(3.05, 0.0, 3.2))
		return
	if kitchen.at_shop():
		_model("hanging_rack", Vector3(-1.9, y + 2.12, -3.75))
	_model("barrel", Vector3(4.6, y, 5.0))
	_model("sacks", Vector3(3.7, y, 4.75), 2.0)


func _build_lights() -> void:
	var y := ShopLayout.F
	var small := layout.tier == 0
	var all := [[Vector3(-0.3, 2.3, 1.9), 1.35, 6.0, true], [Vector3(-0.2, 2.3, -0.6), 0.8, 4.5, false], [Vector3(-1.45, 1.95, 4.35), 1.2, 6.5, false]] if small else [[Vector3(-2.9, 2.75, 1.4), 1.5, 6.5, true], [Vector3(2.3, 2.75, 1.9), 1.35, 6.0, false], [Vector3(-0.4, 2.75, -3.0), 1.2, 5.5, false], [Vector3(3.5, 2.75, -3.2), 0.9, 4.5, false], [Vector3(-1.2, 2.45, 5.2), 1.3, 7.0, false]]
	if layout.tier == 2:
		all.append_array([[Vector3(-1.6, 5.6, 1.0), 1.4, 7.0, false], [Vector3(2.0, 5.6, -3.2), 1.1, 6.0, false]])
	for l: Array in all:
		_lamp(l[0] + Vector3(0, y, 0), l[1], l[2], l[3])
	# Rooms get their own ambient light instead of the open sky.
	var size := Vector3(5.0, 3.6, 5.85) if small else Vector3(10.5, 3.05 if layout.tier == 1 else 5.9, 9.5)
	_room_light(Vector3(0, y + 1.7, 0.92) if small else Vector3(0, y + size.y * 0.5, -0.9), size)


func _lamp(p: Vector3, energy: float, reach: float, shadow: bool) -> void:
	_model("lantern", p)
	var o := OmniLight3D.new()
	o.position = p - Vector3(0, 0.62, 0)
	o.light_color = Color(1.0, 0.77, 0.54)
	o.omni_range = reach
	o.omni_attenuation = 1.1
	o.shadow_enabled = shadow
	o.set_meta("energy", energy)
	o.set_meta("extra", 1.0)
	o.distance_fade_enabled = true
	o.distance_fade_begin = 45.0
	o.distance_fade_shadow = 14.0
	_dressing.add_child(o)
	_lamps.append(o)


func _room_light(at: Vector3, size: Vector3) -> void:
	var probe := ReflectionProbe.new()
	probe.size = size
	probe.position = at
	probe.interior = true
	probe.box_projection = true
	probe.enable_shadows = false
	probe.intensity = 0.35
	probe.ambient_mode = ReflectionProbe.AMBIENT_COLOR
	probe.ambient_color = Color(0.86, 0.76, 0.66)
	probe.ambient_color_energy = 0.34
	probe.update_mode = ReflectionProbe.UPDATE_ONCE
	probe.max_distance = 14.0
	_dressing.add_child(probe)
	_probes.append(probe)


func is_inside(p: Vector3) -> bool:
	return layout.is_inside(to_local(p))


## Runs once per frame. `dh` is the in-game time that passed, also after sleeping.
func advance(delta: float, dh: float) -> void:
	game.book.now = Vector2(game.world.env.day, game.world.env.hour)
	var p := game.world.player.global_position
	var near := p.distance_to(global_position) < 90.0
	_dressing.visible = near
	door_open = move_toward(door_open, 1.0 if _door_wanted or customers.wants_door() or game.production.staff_at(to_global(ShopLayout.DOOR)) else 0.0, delta * 1.8)
	_door.rotation.y = -smoothstep(0.0, 1.0, door_open) * 1.75
	if near:
		var flick := 1.0 + 0.04 * sin(Time.get_ticks_msec() * 0.011) + 0.03 * sin(Time.get_ticks_msec() * 0.027)
		var dark := 1.0 - smoothstep(5.5, 8.5, game.world.env.hour) * smoothstep(20.5, 17.5, game.world.env.hour)
		for q in _probes:
			q.ambient_color_energy = snappedf(lerpf(0.62, 0.24, dark), 0.02)   # Daylight from the windows.
		for l in _lamps:
			l.light_energy = l.get_meta("energy") * l.get_meta("extra") * flick * lerpf(0.75, 1.25, dark)
	kitchen.advance(delta, dh, near)
	customers.advance(delta, dh, near)


func age(hours: float) -> void:
	for i: Inventory in ([storage, pantry, cold, delivery] as Array[Inventory]) + (stores.values() as Array[Inventory]):
		i.age(hours)
	for f in fixtures:
		for s in f.slots:
			if s:
				s.age(hours)
		f.update_tags()


func buy_supply(id: StringName, n: int) -> bool:
	var cost := supply_price(id) * n
	if game.book.money < cost:
		return false
	game.book.spend(cost)
	ordered[id] = ordered.get(id, 0) + n
	return true


func supply_price(id: StringName) -> int:
	return maxi(ceili(Items.of(id).value * SUPPLIES[String(id)] * (0.84 if game.property.has("depot") else 1.0)), 1)


func deliver() -> void:
	if ordered.is_empty():
		return
	for id in ordered:
		var s := ItemStack.make(id, ordered[id], 0.42)
		delivery.add(s)
	ordered.clear()
	game.world.hud.toast("The carrier left your goods in the crate on the porch.")


func sleep() -> void:
	if _sleeping:
		return
	var w := game.world
	_sleeping = true
	w.player.controls_enabled = false
	await w.hud.fade(1.0, 1.0, "You sleep")
	if w.env.hour > 6.5:
		w.env.day += 1
	w.env.hour = 6.5
	w.player.health = minf(w.player.health + 60.0, 100.0)
	w.player.stamina = 100.0
	await get_tree().create_timer(0.6).timeout
	await w.hud.fade(0.0, 1.2, "")
	w.player.controls_enabled = true
	_sleeping = false
	w.save_game(false)
	w.hud.toast("Morning. Saved.")


## Whether this stands on a shelf now.
func stocks(id: StringName) -> bool:
	return fixtures.any(func(f: ShelfFixture) -> bool: return f.enabled and f.slots.any(func(s: ItemStack) -> bool: return s != null and s.id == id))


func stock_kinds() -> int:
	var k := {}
	for f in fixtures:
		for s in f.slots:
			if s and f.enabled:
				k[s.id] = true
	return k.size()


func to_dict() -> Dictionary:
	var fx := {}
	for f in fixtures:
		fx[f.id] = f.to_dict()
	var kept := {}
	for id in stores:
		kept[id] = stores[id].to_dict()
	# Goods in the arms of customers go back to the storeroom in the saved copy.
	var held := []
	for s in customers.goods_in_hand():
		held.append(s.to_dict())
	return {furnishing = furnishing.to_dict(), fixtures = fx, storage = storage.to_dict(), pantry = pantry.to_dict(), cold = cold.to_dict(), stores = kept, delivery = delivery.to_dict(), ordered = ordered.duplicate(), held = held, kitchen = kitchen.to_dict()}


func from_dict(d: Dictionary) -> void:
	furnishing.from_dict(d.get("furnishing", {}))
	rebuild()
	for f in fixtures:
		f.from_dict(d.get("fixtures", {}).get(f.id, {}))
	storage.from_dict(d.get("storage", {}))
	pantry.from_dict(d.get("pantry", {}))
	cold.from_dict(d.get("cold", {}))
	for id in stores:
		var room := stores[id].max_bulk
		stores[id].from_dict(d.get("stores", {}).get(id, {}))
		stores[id].max_bulk = room
	delivery.from_dict(d.get("delivery", {}))
	for k: String in d.get("ordered", {}):
		if Items.has(StringName(k)):
			ordered[StringName(k)] = int(d.ordered[k])
	for e: Dictionary in d.get("held", []):
		var s := ItemStack.from_dict(e)
		if s:
			storage.add(s)
			if s.count > 0:
				delivery.add(s)
	kitchen.from_dict(d.get("kitchen", {}))
