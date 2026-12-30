class_name Boat
extends Node3D
## A rowing boat. The player sits in it, rows with the movement keys and may stow goods in the bow.

const SPEED := 5.2
const TURN := 1.15
const DRAUGHT := 0.32                 ## Depth of water it needs.
const HOLD := 180.0

var game: Gameplay
var id := ""
var cargo := Inventory.new("Boat", HOLD)
var grip: Hotspot
var rowed := false
var speed := 0.0
var moved := false                    ## False while it still lies where the world put it.
var _hull := Node3D.new()
var _oars: Array[Node3D] = []
var _t := randf() * 9.0
var _stroke := 0.0
var _splash := 0.0


func setup(g: Gameplay, boat_id: String) -> void:
	game = g
	id = boat_id
	name = boat_id
	add_child(_hull)
	var m := ModelSpawner.spawn(_hull, &"boat", Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3.ZERO), 420.0)
	for b in m.find_children("*", "StaticBody3D", true, false):   # The player sits inside; nothing may push them out.
		(b as StaticBody3D).queue_free()
	for s: float in [-1.0, 1.0]:
		var pin := Node3D.new()
		pin.position = Vector3(s * 0.62, 0.62, 0.0)
		_hull.add_child(pin)
		var oar := ModelSpawner.spawn(pin, &"oar", Transform3D(Basis(Vector3.UP, s * PI * 0.5), Vector3(s * 0.45, 0, 0)), 90.0)
		for b in oar.find_children("*", "StaticBody3D", true, false):
			(b as StaticBody3D).queue_free()
		_oars.append(pin)
	grip = Hotspot.make(self, Vector3(1.5, 1.0, 3.9), Vector3(0, 0.45, 0), func() -> String: return "Step ashore" if rowed else "Row the boat", _use, _hull)
	grip.alt_prompt = func() -> String: return "Open the hold   %d / %d l" % [ceili(cargo.bulk()), roundi(HOLD)]
	grip.alt_action = func() -> void: game.ui.open_transfer(cargo)


func _use() -> void:
	if rowed:
		leave()
	elif not game.hands_free():
		game.world.hud.toast("You need both hands for the oars.")
	else:
		rowed = true
		moved = true
		speed = 0.0
		game.count("rowed")
		game.world.player.seat = self
		game.world.hud.toast("%s and %s row, %s and %s steer. %s steps ashore." % ["move_forward", "move_back", "move_left", "move_right", "interact"].map(func(a: String) -> String: return Settings.key_name(a)))
		game.sound(&"splash", global_position)


## Where the player sits.
func seat_transform() -> Transform3D:
	return _hull.global_transform * Transform3D(Basis.IDENTITY, Vector3(0, 0.02, -0.15))


## Puts the player on the nearest firm ground or jetty; without any, into the water beside the boat.
func leave() -> void:
	var p := game.world.player
	var space := get_world_3d().direct_space_state
	var best := Vector3.INF
	var level := global_position.y
	for r: float in [1.5, 2.4, 3.4, 4.6, 5.8]:
		for i in 16:
			var d := Vector2.from_angle(i * TAU / 16.0) * r
			var from := global_position + Vector3(d.x, 2.6, d.y)
			var q := PhysicsRayQueryParameters3D.create(from, from - Vector3(0, 4.2, 0), 1, [p.get_rid()])
			var hit := space.intersect_ray(q)
			if hit and hit.normal.y > 0.7 and hit.position.y > level - 0.5 and hit.position.y < level + 1.7:
				best = hit.position
				break
		if best != Vector3.INF:
			break
	rowed = false
	speed = 0.0
	p.seat = null
	if best == Vector3.INF:
		best = global_position + global_basis.x * 1.6 - Vector3(0, 1.0, 0)
		game.world.hud.toast("No bank within reach. You slip into the water.")
	p.teleport(best + Vector3(0, 0.06, 0), p.facing())


## Water surface at a point, or -INF where the boat cannot float.
func _water(x: float, z: float) -> float:
	var d := game.world.data
	var h := d.height_at(x, z)
	var w := d.water_level_at(x, z, h)
	return w if w - h > DRAUGHT and absf(x) < Player.EDGE + 40.0 and absf(z) < Player.EDGE + 40.0 else -INF


func _physics_process(delta: float) -> void:
	_t += delta
	var push := 0.0
	var turn := 0.0
	if rowed:
		var pl := game.world.player
		if pl.health <= 0.0 or pl.seat != self:
			rowed = false
			pl.seat = null
			return
		if pl.controls_enabled:
			push = Input.get_action_strength("move_forward") - Input.get_action_strength("move_back") * 0.6
			turn = Input.get_action_strength("move_left") - Input.get_action_strength("move_right")
		var fast := 1.35 if pl.controls_enabled and Input.is_action_pressed("sprint") and pl.stamina > 4.0 and push > 0.0 else 1.0
		if fast > 1.0:
			pl.stamina = maxf(pl.stamina - delta * 7.0, 0.0)
		var loaded := clampf(1.0 - (cargo.weight() + game.pack.weight()) / 700.0, 0.55, 1.0)
		speed = lerpf(speed, push * SPEED * fast * loaded, 1.0 - exp(-delta * 1.3))
		rotation.y += turn * TURN * delta * clampf(0.45 + absf(speed) / SPEED, 0.45, 1.0)
	else:
		speed = lerpf(speed, 0.0, 1.0 - exp(-delta * 1.5))
	if absf(speed) > 0.02:
		_advance(delta)
	var tilt := Vector3(sin(_t * 0.9) * 0.018, 0, sin(_t * 1.3 + 1.0) * 0.03 - turn * 0.04)
	_hull.rotation = tilt
	_hull.position.y = -0.16 + sin(_t * 1.1) * 0.025
	_row(delta, push, turn)


func _advance(delta: float) -> void:
	var ahead := global_basis.z * signf(speed)
	var next := global_position + global_basis.z * speed * delta
	var level := _water(next.x + ahead.x * 1.5, next.z + ahead.z * 1.5)
	var here := _water(next.x, next.z)
	var blocked := level == -INF or here == -INF or absf(level - global_position.y) > 0.35
	if not blocked:   # Jetties, rocks and wrecks.
		var ball := SphereShape3D.new()
		ball.radius = 0.62
		var q := PhysicsShapeQueryParameters3D.new()
		q.shape = ball
		q.transform.origin = next + ahead * 1.3 + Vector3(0, 0.85, 0)
		q.collision_mask = 1
		q.exclude = [game.world.player.get_rid()]
		blocked = not get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()
	if blocked:
		if absf(speed) > 1.5:
			game.sound(&"place", global_position)
		speed = 0.0
		return
	global_position = Vector3(next.x, lerpf(global_position.y, here, 1.0 - exp(-delta * 6.0)), next.z)


func _row(delta: float, push: float, turn: float) -> void:
	var busy := rowed and (absf(push) > 0.05 or absf(turn) > 0.05)
	if busy:
		_stroke += delta * 3.4
		_splash -= delta
		if _splash <= 0.0:
			_splash = TAU / 3.4
			game.sound(&"oar", global_position, -8.0)
	for i in 2:
		var s := -1.0 if i == 0 else 1.0
		var dir := signf(push) if absf(push) > 0.05 else s * signf(turn) * -1.0
		var a := _stroke * dir
		var want := Vector3(0, sin(a) * 0.55 * s, s * (-0.30 + 0.16 * cos(a))) if busy else Vector3(0, s * 1.15, s * 0.04)
		_oars[i].rotation = _oars[i].rotation.lerp(want, 1.0 - exp(-delta * 10.0))


func to_dict() -> Dictionary:
	return {x = global_position.x, y = global_position.y, z = global_position.z, yaw = rotation.y, cargo = cargo.to_dict()}


func from_dict(d: Dictionary) -> void:
	moved = true
	global_position = Vector3(d.x, d.y, d.z)
	rotation.y = d.yaw
	cargo.from_dict(d.cargo)
