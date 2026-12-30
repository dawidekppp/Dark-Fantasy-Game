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
var cold := Inventory.new("Cold chest", 150.0, 0.33)
var delivery := Inventory.new("Delivery crate", 9999.0)
var ordered: Dictionary[StringName, int] = {}
var layout := ShopLayout.new()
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
var _probe: ReflectionProbe


func setup(g: Gameplay) -> void:
	game = g
	var w := g.world.data
	var v := Vector2(0, -19).rotated(-w.settlement_rot)
	var x := w.settlement.x + v.x
	var z := w.settlement.z + v.y
	position = Vector3(x, w.height_at(x, z), z)
	rotation.y = w.settlement_rot
	add_child(kitchen)
	kitchen.setup(self)
	add_child(customers)
	customers.setup(self)
	game.book.changed.connect(func() -> void:
		for s in fixtures:
			s.update_tags())
	rebuild()


## Puts up the house for the present size of the shop. Goods stay where they are; what stood on a shelf that no longer
## fits goes to the storeroom.
func rebuild() -> void:
	var goods := {}
	for f in fixtures:
		goods[f.id] = f.to_dict()
	if _house:
		customers.clear()
		remove_child(_house)
		_house.queue_free()
		Footprints.drop(position)
	fixtures.clear()
	_signs.clear()
	_lamps.clear()
	layout = ShopLayout.new(game.book.tier)
	_house = Node3D.new()
	add_child(_house)
	_dressing = Node3D.new()
	_house.add_child(_dressing)
	kitchen.rebuild()
	_build_house()
	_build_fixtures()
	_build_storage()
	_build_decor()
	_build_lights()
	for f in fixtures:
		if goods.has(f.id):
			f.from_dict(goods[f.id])
			goods.erase(f.id)
	for left: Dictionary in goods.values():
		var f := ShelfFixture.create(game, "", "", false)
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
		mi.visibility_range_end = 60.0 if not name_id in ["hut", "building", "building_tall"] else 1400.0
	return n


func _build_house() -> void:
	var b: Node3D = _model(["hut", "building", "building_tall"][layout.tier], Vector3.ZERO, 0.0, _house)
	for mi: MeshInstance3D in b.find_children("*", "MeshInstance3D", true, false):
		var body := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		cs.shape = mi.mesh.create_trimesh_shape()
		body.add_child(cs)
		mi.add_child(body)
		Footprints.add(global_transform, mi.mesh.get_aabb(), 0.6)
	var solids := StaticBody3D.new()
	_house.add_child(solids)
	for k: String in layout.solids():
		var s: Array = layout.solids()[k]
		if k.begins_with("shelf") or k == "table":
			continue
		_solid(solids, Vector3(s[2], s[4], s[3]), Transform3D(Basis.IDENTITY, Vector3(s[0], ShopLayout.F + s[4] * 0.5, s[1])))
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


func _build_fixtures() -> void:
	for f: Array in layout.shelves():
		var s := ShelfFixture.create(game, f[0], f[1], f[0] == "table")
		s.position = f[2] + Vector3(0, ShopLayout.F, 0)
		s.rotation.y = f[3]
		s.stand = f[4] + Vector3(0, ShopLayout.F, 0)
		var sol: Array = layout.solids()[f[0]]
		var body := StaticBody3D.new()
		var side: bool = absf(f[3]) > 0.1
		_solid(body, Vector3(sol[3] if side else sol[2], sol[4], sol[2] if side else sol[3]), Transform3D(Basis.IDENTITY, Vector3(0, sol[4] * 0.5, 0)))
		s.add_child(body)
		_dressing.add_child(s)
		s.changed.connect(func() -> void: game.ui.refresh())
		fixtures.append(s)


func apply_upgrades() -> void:
	var on: Array[String] = ["counter", "shelf_a", "shelf_d"]
	on.append_array(["pantry", "rack", "bed"] if layout.tier == 0 else ["table", "bench", "barrel_front"])
	for s in fixtures:
		if s.id in ["shelf_b", "shelf_c"]:
			var have := game.book.has(StringName(s.id))
			if s.enabled != have:
				s.set_enabled(have)
			if have:
				on.append(s.id)
	storage.max_bulk = [160.0, 400.0, 700.0][layout.tier] + (250.0 if game.book.has(&"storage_2") else 0.0) + (250.0 if layout.tier > 0 and kitchen.stage != "shop" else 0.0) + game.property.storage()
	layout.build(on)
	for l in _lamps:
		l.set_meta("extra", 1.35 if game.book.has(&"fittings") else 1.0)
	_update_sign()


func _container(inv: Inventory, size: Vector3, at: Vector3, shown: Node3D, verb: String) -> Hotspot:
	return _spot(size, at + Vector3(0, ShopLayout.F, 0), func() -> String: return "%s   %d / %d l" % [verb, ceili(inv.bulk()), inv.max_bulk] if inv != delivery else ("" if inv.stacks.is_empty() else "Unpack the delivery"),
		func() -> void: game.ui.open_transfer(inv), shown)


func _build_storage() -> void:
	var y := ShopLayout.F
	var small := layout.tier == 0
	var sol := layout.solids()
	var rack := Vector3(sol.rack[0], y, sol.rack[1])
	_container(storage, Vector3(2.3, 2.1, 0.8) if small else Vector3(0.8, 2.1, 2.3), rack + Vector3(0, 1.05 - y, 0), _model("storage_rack", rack, 0.0 if small else -PI / 2), "Open the storeroom")
	if not small:
		var chest := _model("chest_cold", Vector3(4.75, y, -2.2), -PI / 2)
		_container(cold, Vector3(0.85, 1.0, 1.25), Vector3(4.7, 0.5, -2.2), chest, "Open the cold chest")
	var larder := Vector3(sol.pantry[0], y, sol.pantry[1])
	_container(pantry, Vector3(0.65, 2.0, 1.6) if small else Vector3(1.6, 2.0, 0.65), larder + Vector3(0, 1.0 - y, 0), _model("pantry", larder, -PI / 2 if small else 0.0), "Open the pantry")
	var out := crate_place()
	var crate := _model("crate_delivery", out, 0.08)
	_solid(_body_on(crate), Vector3(1.1, 0.62, 0.8), Transform3D(Basis.IDENTITY, Vector3(0, 0.31, 0)))
	_spot(Vector3(1.3, 0.9, 1.0), out + Vector3(0, 0.45, 0), func() -> String: return "" if delivery.stacks.is_empty() else "Unpack the delivery", func() -> void: game.ui.open_transfer(delivery), crate)
	var desk := Vector3(sol.counter[0], y, sol.counter[1])
	_model("counter_small" if small else "counter", desk)
	var side := -0.5 if small else -0.8
	var ledger := _model("ledger", desk + Vector3(side, 1.0, -0.06), PI)
	_spot(Vector3(0.6 if small else 0.8, 0.5, 0.75), desk + Vector3(side, 1.15, 0), func() -> String: return "" if customers.waiting() else "Read the shop ledger", game.ui.open_ledger, ledger)
	var box := _model("coinbox", desk + Vector3(0.35 if small else -0.05, 1.0, 0.05))
	var till := _spot(Vector3(0.9 if small else 1.6, 0.9, 1.0), desk + Vector3(0.35 if small else -0.05, 1.0, 0), customers.serve_prompt, customers.serve, box)
	till.name = "Till"
	var note := Vector3(2.36, y + 1.62, 0.55) if small else Vector3(3.35, y + 1.62, -1.31)
	var board := _model("order_board", note, -PI / 2 if small else 0.0)
	_spot(Vector3(0.3, 0.9, 1.1) if small else Vector3(1.1, 0.9, 0.3), note, func() -> String: return "Read the order board   %d open" % game.book.orders.size(), game.ui.open_orders, board)
	if layout.tier < 2:
		_bed(Vector3(sol.bed[0], y, sol.bed[1]), PI / 2 if small else 0.0)
	else:
		_upstairs()


func _bed(at: Vector3, yaw: float) -> void:
	_spot(Vector3(1.0, 0.8, 2.0) if yaw == 0.0 else Vector3(2.0, 0.8, 1.0), at + Vector3(0, 0.4, 0), func() -> String: return "Sleep until morning", sleep, _model("bed", at, yaw))


## Living quarters and a second storeroom above the shop.
func _upstairs() -> void:
	var y := UPPER
	_bed(Vector3(-4.4, y, -4.4), 0.0)
	for z: float in [-0.6, 2.2]:
		_container(storage, Vector3(0.8, 2.1, 2.3), Vector3(4.75, y - ShopLayout.F + 1.05, z), _model("storage_rack", Vector3(4.78, y, z), -PI / 2), "Open the storeroom")
	for e: Array in [[&"wardrobe", -2.6, -5.2, 0.0], [&"bookshelf", -4.95, -1.4, PI * 0.5], [&"table_round", -1.6, 1.0, 0.0], [&"chair_a", -2.6, 1.3, PI * 0.5], [&"chair_a", -0.7, 0.4, -PI * 0.5], [&"rug_a", -1.7, 0.9, 0.2], [&"chest_a", 0.4, -5.2, 0.0], [&"candelabra", -4.7, 3.2, 0.0], [&"crate_b", 2.6, 3.2, 0.3], [&"barrel_a", 1.8, -5.1, 0.0]]:
		ModelSpawner.spawn(_dressing, e[0], Transform3D(Basis(Vector3.UP, e[3]), Vector3(e[1], y, e[2])), 42.0, true, true)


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
		_model("candle_stand", Vector3(2.02, y + 1.0, 0.75))
		_model("stool", Vector3(0.45, y, -0.45), 0.4)
		_model("broom", Vector3(-2.2, y, -0.98), 0.4).rotation.z = 0.12
		_model("sacks", Vector3(1.9, 0.0, 4.7), 2.0).scale = Vector3.ONE * 0.8
		_model("barrel", Vector3(3.05, 0.0, 3.2))
		return
	_model("rug", Vector3(0.1, y, 1.9))
	_model("bench", Vector3(2.7, y, 3.5))
	_model("barrel", Vector3(-0.95, y, 3.45)).scale = Vector3.ONE * 0.86
	_model("candle_stand", Vector3(-0.95, y + 0.75, 3.45))
	_model("sacks", Vector3(3.3, y, -5.1), 0.4)
	_model("broom", Vector3(1.72, y, -3.6), 0.4).rotation.z = 0.12
	_model("candle_stand", Vector3(4.45, y + 0.82, -2.6))
	_model("stool", Vector3(3.0, y, -0.75), 0.4)
	_model("stool", Vector3(-0.2, y, -2.5), 1.0)
	if kitchen.at_shop():
		_model("hanging_rack", Vector3(-1.9, y + 2.12, -3.75))
	else:   # The cooking moved out, so the back room holds goods.
		_container(storage, Vector3(0.8, 2.1, 2.3), Vector3(-4.75, 1.05, -3.5), _model("storage_rack", Vector3(-4.8, y, -3.5), PI / 2), "Open the storeroom")
		_model("barrel", Vector3(-2.6, y, -5.15))
		_model("sacks", Vector3(-1.5, y, -5.0), 0.8)
	_model("barrel", Vector3(4.6, y, 5.0))
	_model("sacks", Vector3(3.7, y, 4.75), 2.0)
	_model("bench", Vector3(-2.9, y, 4.25)).visible = false


func _build_lights() -> void:
	var y := ShopLayout.F
	var small := layout.tier == 0
	var all := [[Vector3(-0.3, 2.3, 1.9), 1.35, 6.0, true], [Vector3(-0.2, 2.3, -0.6), 0.8, 4.5, false], [Vector3(-1.45, 1.95, 4.35), 1.2, 6.5, false]] if small else [[Vector3(-2.9, 2.75, 1.4), 1.5, 6.5, true], [Vector3(2.3, 2.75, 1.9), 1.35, 6.0, false], [Vector3(-0.4, 2.75, -3.0), 1.2, 5.5, false], [Vector3(3.5, 2.75, -3.2), 0.9, 4.5, false], [Vector3(-1.2, 2.45, 5.2), 1.3, 7.0, false]]
	if layout.tier == 2:
		all.append_array([[Vector3(-1.6, 5.6, 1.0), 1.4, 7.0, false], [Vector3(2.0, 5.6, -3.2), 1.1, 6.0, false]])
	for l: Array in all:
		var p: Vector3 = l[0] + Vector3(0, y, 0)
		_model("lantern", p)
		var o := OmniLight3D.new()
		o.position = p - Vector3(0, 0.62, 0)
		o.light_color = Color(1.0, 0.77, 0.54)
		o.omni_range = l[2]
		o.omni_attenuation = 1.1
		o.shadow_enabled = l[3]
		o.set_meta("energy", l[1])
		o.set_meta("extra", 1.0)
		o.distance_fade_enabled = true
		o.distance_fade_begin = 45.0
		o.distance_fade_shadow = 14.0
		_dressing.add_child(o)
		_lamps.append(o)
	# Rooms get their own ambient light instead of the open sky.
	var probe := ReflectionProbe.new()
	probe.size = Vector3(5.0, 3.6, 5.85) if small else Vector3(10.5, 3.05 if layout.tier == 1 else 5.9, 9.5)
	probe.position = Vector3(0, y + 1.7, 0.92) if small else Vector3(0, y + probe.size.y * 0.5, -0.9)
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
	_probe = probe


func is_inside(p: Vector3) -> bool:
	return layout.is_inside(to_local(p))


## Runs once per frame. `dh` is the in-game time that passed, also after sleeping.
func advance(delta: float, dh: float) -> void:
	var p := game.world.player.global_position
	var near := p.distance_to(global_position) < 90.0
	_dressing.visible = near
	door_open = move_toward(door_open, 1.0 if _door_wanted or customers.wants_door() or game.production.staff_at(to_global(ShopLayout.DOOR)) else 0.0, delta * 1.8)
	_door.rotation.y = -smoothstep(0.0, 1.0, door_open) * 1.75
	if near:
		var flick := 1.0 + 0.04 * sin(Time.get_ticks_msec() * 0.011) + 0.03 * sin(Time.get_ticks_msec() * 0.027)
		var dark := 1.0 - smoothstep(5.5, 8.5, game.world.env.hour) * smoothstep(20.5, 17.5, game.world.env.hour)
		_probe.ambient_color_energy = snappedf(lerpf(0.62, 0.24, dark), 0.02)   # Daylight from the windows.
		for l in _lamps:
			l.light_energy = l.get_meta("energy") * l.get_meta("extra") * flick * lerpf(0.75, 1.25, dark)
	kitchen.advance(delta, dh, near)
	customers.advance(delta, dh, near)


func age(hours: float) -> void:
	for i: Inventory in [storage, pantry, cold, delivery]:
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
	# Goods in the arms of customers go back to the storeroom in the saved copy.
	var held := []
	for s in customers.goods_in_hand():
		held.append(s.to_dict())
	return {fixtures = fx, storage = storage.to_dict(), pantry = pantry.to_dict(), cold = cold.to_dict(), delivery = delivery.to_dict(), ordered = ordered.duplicate(), held = held, kitchen = kitchen.to_dict()}


func from_dict(d: Dictionary) -> void:
	for f in fixtures:
		f.from_dict(d.get("fixtures", {}).get(f.id, {}))
	storage.from_dict(d.get("storage", {}))
	pantry.from_dict(d.get("pantry", {}))
	cold.from_dict(d.get("cold", {}))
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
