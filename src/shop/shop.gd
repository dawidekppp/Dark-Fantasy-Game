class_name Shop
extends Node3D
## The player's shop as a place: building, furniture, storage, doors and lights. Rules live in ShopBook,
## customers in CustomerFlow, cooking in Kitchen. Stays in memory for the whole game.

const M := "res://assets/models/shop/"
const SUPPLIES := {   ## Goods the carrier brings overnight, with the price factor.
	flour = 1.1, grain = 1.1, milk = 1.2, butter = 1.2, egg = 1.2, salt = 1.15, pepper = 1.25, carrot = 1.15, turnip = 1.15, cabbage = 1.15, apple = 1.2, rabbit_meat = 1.35, boar_meat = 1.35, trout = 1.35,
	firewood = 1.2, candle = 0.85, rope = 0.85, lantern_oil = 0.85, bandage = 0.85, knife = 0.85, blanket = 0.85,
	iron_ore = 1.25, coal = 1.3, log = 1.5, flax = 1.3, hide = 1.35, tallow = 1.3, reed_bundle = 1.4, nails = 1.3, honeycomb = 1.4, yarrow = 1.5,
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
var _dressing := Node3D.new()      ## Hidden when the player is far away.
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
	add_child(_dressing)
	_build_house()
	_build_fixtures()
	_build_storage()
	_build_decor()
	_build_lights()
	add_child(kitchen)
	kitchen.setup(self)
	add_child(customers)
	customers.setup(self)
	apply_upgrades()


func _model(name_id: String, p: Vector3, yaw := 0.0, parent: Node3D = null) -> Node3D:
	var n: Node3D = (load(M + name_id + ".glb") as PackedScene).instantiate()
	MaterialLibrary.apply(n)
	n.position = p
	n.rotation.y = yaw
	(parent if parent else _dressing).add_child(n)
	for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		mi.visibility_range_end = 60.0 if name_id != "building" else 1400.0
	return n


func _build_house() -> void:
	var b: Node3D = _model("building", Vector3.ZERO, 0.0, self)
	for mi: MeshInstance3D in b.find_children("*", "MeshInstance3D", true, false):
		var body := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		cs.shape = mi.mesh.create_trimesh_shape()
		body.add_child(cs)
		mi.add_child(body)
	var solids := StaticBody3D.new()
	add_child(solids)
	for k: String in ShopLayout.SOLIDS:
		var s: Array = ShopLayout.SOLIDS[k]
		if k.begins_with("shelf") or k == "table":
			continue
		_solid(solids, Vector3(s[2], s[4], s[3]), Transform3D(Basis.IDENTITY, Vector3(s[0], ShopLayout.F + s[4] * 0.5, s[1])))
	# One smooth surface from the ground over steps, porch and sill into the room. The player catches on lips of 2 cm.
	var line: Array[Vector2] = [Vector2(2.7, 0.30), Vector2(3.0, 0.368), Vector2(5.9, 0.368), Vector2(6.25, 0.31), Vector2(7.3, -0.2), Vector2(2.7, -0.2)]   # z, y
	var points := PackedVector3Array()
	for q in line:
		points.append(Vector3(-1.45, q.y, q.x))
		points.append(Vector3(1.45, q.y, q.x))
	var way := CollisionShape3D.new()
	var hull := ConvexPolygonShape3D.new()
	hull.points = points
	way.shape = hull
	solids.add_child(way)
	_door = _model("door", Vector3.ZERO, 0.0, self).find_child("door*", true, false)
	var leaf := AnimatableBody3D.new()
	leaf.sync_to_physics = false
	leaf.collision_layer = 1 | Hotspot.LAYER
	leaf.collision_mask = 0
	_solid(leaf, Vector3(1.18, 2.15, 0.07), Transform3D(Basis.IDENTITY, Vector3(0.6, 1.08, 0)))
	_door.add_child(leaf)
	var h := Hotspot.make(self, Vector3(1.2, 2.1, 0.5), ShopLayout.DOOR + Vector3(0, 1.05, 0), func() -> String: return "Close the door" if _door_wanted else "Open the door", func() -> void: set_door(not _door_wanted), _door)
	h.name = "DoorSpot"
	var sign_root := _model("open_sign", Vector3(0.95, ShopLayout.F + 1.55, 4.03), 0.0, self)
	for part: String in ["open", "shut"]:
		_signs.append(sign_root.find_child(part + "*", true, false))
	Hotspot.make(self, Vector3(0.55, 0.6, 0.35), Vector3(0.95, ShopLayout.F + 1.5, 4.1), _sign_prompt, func() -> void: set_open(not game.book.is_open), sign_root)
	# The same sign can be turned from inside.
	Hotspot.make(self, Vector3(0.5, 0.6, 0.3), Vector3(0.95, ShopLayout.F + 1.5, 3.65), _sign_prompt, func() -> void: set_open(not game.book.is_open), sign_root)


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
	game.world.hud.toast("The shop is open. People come between 7 and 20." if on else "The shop is closed.")


func _update_sign() -> void:
	_signs[0].visible = game.book.is_open
	_signs[1].visible = not game.book.is_open


func set_door(on: bool) -> void:
	if on != _door_wanted:
		_door_wanted = on
		game.sound(&"door", to_global(ShopLayout.DOOR))


func _build_fixtures() -> void:
	for f: Array in [["shelf_a", "Long shelf", Vector3(-4.9, 0, 2.4), PI / 2, Vector3(-4.1, 0, 2.4)], ["shelf_d", "Back shelf", Vector3(-2.6, 0, -1.09), 0.0, Vector3(-2.6, 0, -0.35)], ["table", "Display table", Vector3(-1.9, 0, 1.5), 0.0, Vector3(-1.9, 0, 2.45)],
			["shelf_b", "Side shelf", Vector3(-4.9, 0, 0.1), PI / 2, Vector3(-4.1, 0, 0.1)], ["shelf_c", "Window shelf", Vector3(4.9, 0, 2.6), -PI / 2, Vector3(4.1, 0, 2.6)]]:
		var s := ShelfFixture.create(game, f[0], f[1], f[0] == "table")
		s.position = f[2] + Vector3(0, ShopLayout.F, 0)
		s.rotation.y = f[3]
		s.stand = f[4] + Vector3(0, ShopLayout.F, 0)
		var sol: Array = ShopLayout.SOLIDS[f[0]]
		var body := StaticBody3D.new()
		var side: bool = absf(f[3]) > 0.1
		_solid(body, Vector3(sol[3] if side else sol[2], sol[4], sol[2] if side else sol[3]), Transform3D(Basis.IDENTITY, Vector3(0, sol[4] * 0.5, 0)))
		s.add_child(body)
		_dressing.add_child(s)
		s.changed.connect(func() -> void: game.ui.refresh())
		fixtures.append(s)
	game.book.changed.connect(func() -> void:
		for s in fixtures:
			s.update_tags())


func apply_upgrades() -> void:
	var on: Array[String] = ["counter", "shelf_a", "shelf_d", "table", "bench", "barrel_front"]
	for s in fixtures:
		if s.id in ["shelf_b", "shelf_c"]:
			var have := game.book.has(StringName(s.id))
			if s.enabled != have:
				s.set_enabled(have)
			if have:
				on.append(s.id)
	storage.max_bulk = 800.0 if game.book.has(&"storage_2") else 400.0
	layout = ShopLayout.new()
	layout.build(on)
	for l in _lamps:
		l.set_meta("extra", 1.35 if game.book.has(&"fittings") else 1.0)
	_update_sign()


func _container(inv: Inventory, size: Vector3, at: Vector3, shown: Node3D, verb: String) -> Hotspot:
	return Hotspot.make(self, size, at + Vector3(0, ShopLayout.F, 0), func() -> String: return "%s   %d / %d l" % [verb, ceili(inv.bulk()), inv.max_bulk] if inv != delivery else ("" if inv.stacks.is_empty() else "Unpack the delivery"),
		func() -> void: game.ui.open_transfer(inv), shown)


func _build_storage() -> void:
	var y := ShopLayout.F
	_container(storage, Vector3(0.8, 2.1, 2.3), Vector3(4.75, 1.05, -4.3), _model("storage_rack", Vector3(4.83, y, -4.3), -PI / 2), "Open the storeroom")
	var chest := _model("chest_cold", Vector3(4.75, y, -2.2), -PI / 2)
	_container(cold, Vector3(0.85, 1.0, 1.25), Vector3(4.7, 0.5, -2.2), chest, "Open the cold chest")
	_container(pantry, Vector3(1.6, 2.0, 0.65), Vector3(0.75, 1.0, -5.2), _model("pantry", Vector3(0.75, y, -5.27)), "Open the pantry")
	var crate := _model("crate_delivery", Vector3(-3.9, y, 4.85), 0.08)
	_solid(_body_on(crate), Vector3(1.1, 0.62, 0.8), Transform3D(Basis.IDENTITY, Vector3(0, 0.31, 0)))
	_container(delivery, Vector3(1.3, 0.9, 1.0), Vector3(-3.9, 0.45, 4.85), crate, "Unpack the delivery")
	_model("counter", Vector3(3.35, y, 0.3))
	var ledger := _model("ledger", Vector3(2.55, y + 1.0, 0.24), PI)
	Hotspot.make(self, Vector3(0.8, 0.5, 0.75), Vector3(2.5, y + 1.15, 0.3), func() -> String: return "" if customers.waiting() else "Read the shop ledger", game.ui.open_ledger, ledger)
	var box := _model("coinbox", Vector3(3.3, y + 1.0, 0.42))
	var till := Hotspot.make(self, Vector3(1.6, 0.9, 1.0), Vector3(3.3, y + 1.0, 0.3), customers.serve_prompt, customers.serve, box)
	till.name = "Till"
	var board := _model("order_board", Vector3(3.35, y + 1.62, -1.31))
	Hotspot.make(self, Vector3(1.1, 0.9, 0.3), Vector3(3.35, y + 1.55, -1.25), func() -> String: return "Read the order board   %d open" % game.book.orders.size(), game.ui.open_orders, board)
	var bed := _model("bed", Vector3(2.55, y, -4.5))
	Hotspot.make(self, Vector3(1.0, 0.8, 2.0), Vector3(2.55, y + 0.4, -4.5), func() -> String: return "Sleep until morning", sleep, bed)


static func _body_on(n: Node3D) -> StaticBody3D:
	var b := StaticBody3D.new()
	n.add_child(b)
	return b


func _build_decor() -> void:
	var y := ShopLayout.F
	_model("rug", Vector3(0.1, y, 1.9))
	_model("bench", Vector3(2.7, y, 3.5))
	_model("barrel", Vector3(-0.95, y, 3.45)).scale = Vector3.ONE * 0.86
	_model("candle_stand", Vector3(-0.95, y + 0.75, 3.45))
	_model("sacks", Vector3(3.3, y, -5.1), 0.4)
	_model("broom", Vector3(1.72, y, -3.6), 0.4).rotation.z = 0.12
	_model("candle_stand", Vector3(4.45, y + 0.82, -2.6))
	_model("stool", Vector3(3.0, y, -0.75), 0.4)
	_model("stool", Vector3(-0.2, y, -2.5), 1.0)
	_model("hanging_rack", Vector3(-1.9, y + 2.12, -3.75))
	_model("barrel", Vector3(4.6, y, 5.0))
	_model("sacks", Vector3(3.7, y, 4.75), 2.0)
	_model("bench", Vector3(-2.9, y, 4.25)).visible = false


func _build_lights() -> void:
	var y := ShopLayout.F
	for l: Array in [[Vector3(-2.9, 2.75, 1.4), 1.5, 6.5, true], [Vector3(2.3, 2.75, 1.9), 1.35, 6.0, false], [Vector3(-0.4, 2.75, -3.0), 1.2, 5.5, false], [Vector3(3.5, 2.75, -3.2), 0.9, 4.5, false], [Vector3(-1.2, 2.45, 5.2), 1.3, 7.0, false]]:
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
	probe.size = Vector3(10.5, 3.05, 9.5)
	probe.position = Vector3(0, y + 1.52, -0.9)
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
	var l := to_local(p)
	return absf(l.x) < 5.3 and l.z > -5.7 and l.z < 3.9 and l.y > -0.5 and l.y < 3.6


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
	kitchen.from_dict(d.get("kitchen", {}))
