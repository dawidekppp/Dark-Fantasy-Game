class_name Handcart
extends Node3D
## A cart the player pulls. Big, slow, and no friend of steep ground.

const LENGTH := 1.9
const MAX_SLOPE := 0.42

var game: Gameplay
var cargo := Inventory.new("Handcart", 260.0)
var pulled := false
var _load: Node3D = Node3D.new()


func setup(g: Gameplay) -> void:
	game = g
	var m: Node3D = (load("res://assets/models/shop/handcart.glb") as PackedScene).instantiate()
	MaterialLibrary.apply(m)
	add_child(m)
	add_child(_load)
	var h := Hotspot.make(self, Vector3(1.3, 0.9, 2.6), Vector3(0, 0.6, 0.3), func() -> String: return "" if pulled else "Open the cart   %d / %d l" % [cargo.bulk(), cargo.max_bulk],
		func() -> void: game.ui.open_transfer(cargo), m)
	h.alt_prompt = func() -> String: return "" if pulled else "Pull the cart"
	h.alt_action = func() -> void:
		if game.hands == null:
			set_pulled(true)
	cargo.changed.connect(_show_load)


func set_pulled(on: bool) -> void:
	pulled = on
	game.world.hud.toast("You take the handles. G lets go." if on else "You set the cart down.")


func place(p: Vector3, yaw: float) -> void:
	global_position = Vector3(p.x, game.world.data.height_at(p.x, p.z), p.z)
	rotation.y = yaw
	_settle()


func _settle() -> void:
	var n := game.world.data.normal_at(global_position.x, global_position.z, 1.0)
	var yaw := rotation.y
	basis = Basis(Quaternion(Vector3.UP, n)) * Basis(Vector3.UP, yaw) if n.y < 0.9999 else Basis(Vector3.UP, yaw)


## Speed factor while pulling, 0 when the ground ahead is too steep.
func drag() -> float:
	return 0.78 - clampf(cargo.weight() / 420.0, 0.0, 0.35)


func _physics_process(_delta: float) -> void:
	if not pulled:
		return
	var p := game.world.player
	var to := p.global_position - global_position
	to.y = 0.0
	if p.mode != Player.Mode.GROUND or to.length() > 6.0:
		set_pulled(false)
		return
	if to.length() > LENGTH:
		var dir := to.normalized()
		var next := global_position + dir * (to.length() - LENGTH)
		var d := game.world.data
		var h := d.height_at(next.x, next.z)
		if (h - d.height_at(next.x - dir.x, next.z - dir.z)) > MAX_SLOPE or d.water_level_at(next.x, next.z, h) - h > 0.45:
			if to.length() > LENGTH + 0.9:
				game.world.hud.toast("The cart will not go there.")
				set_pulled(false)
			return
		global_position = Vector3(next.x, h, next.z)
		basis = Basis(Vector3.UP, atan2(dir.x, dir.z))
		rotation.y = atan2(dir.x, dir.z)
		_settle()


func _show_load() -> void:
	for c in _load.get_children():
		c.queue_free()
	for i in mini(cargo.stacks.size(), 9):
		var m := Items.model(cargo.stacks[i].id)
		m.position = Vector3(-0.32 + 0.32 * (i % 3), 0.6, -0.5 + 0.45 * (i / 3))
		m.rotation.y = i * 1.3
		_load.add_child(m)


func to_dict() -> Dictionary:
	return {x = global_position.x, z = global_position.z, yaw = rotation.y, cargo = cargo.to_dict()}
