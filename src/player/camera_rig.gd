class_name CameraRig
extends Node3D
## Orbit camera with collision, zoom, sprint field of view and an over-the-shoulder offset.

var yaw := 0.0
var pitch := -0.12
var distance := 4.6
var camera := Camera3D.new()
var indoors := false      ## Set by World: rooms are small, so the camera moves in close.
var _arm := SpringArm3D.new()
var _target: Node3D
var _wanted := 4.6
var _smooth := Vector3.ZERO
var _shake := 0.0


func setup(target: CharacterBody3D) -> void:
	_target = target
	var ball := SphereShape3D.new()
	ball.radius = 0.22
	_arm.shape = ball
	_arm.collision_mask = 1
	_arm.margin = 0.05
	_arm.add_excluded_object(target.get_rid())
	add_child(_arm)
	_arm.add_child(camera)
	camera.near = 0.08
	camera.far = 9000.0
	camera.make_current()
	snap()


func snap() -> void:
	_smooth = _target.global_position


## Shakes the view, for heavy footsteps and blows. 1 is strong.
func shake(strength: float) -> void:
	_shake = maxf(_shake, minf(strength, 1.2))


func _unhandled_input(event: InputEvent) -> void:
	if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return
	if event is InputEventMouseMotion:
		var s: float = 0.0024 * Settings.get_value("mouse_sensitivity")
		yaw = wrapf(yaw - event.relative.x * s, -PI, PI)
		pitch = clampf(pitch - event.relative.y * s * (-1.0 if Settings.get_value("invert_y") else 1.0), -1.35, 1.1)
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_wanted = maxf(_wanted * 0.88, 1.8)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_wanted = minf(_wanted * 1.13, 9.0)


func _process(delta: float) -> void:
	if _target == null:
		return
	var p := _target.global_position
	# Follow sideways motion exactly, smooth out steps and bumps.
	_smooth = Vector3(p.x, lerpf(_smooth.y, p.y, 1.0 - exp(-delta * 14.0)), p.z)
	global_position = _smooth + Vector3(0, 1.55, 0)
	rotation = Vector3(pitch, yaw, 0)
	distance = lerpf(distance, minf(_wanted, 2.3) if indoors else _wanted, 1.0 - exp(-delta * (5.0 if indoors else 8.0)))
	_arm.position = Vector3(0.42 * clampf(distance / 4.0, 0.4, 1.0), 0.12, 0)
	_arm.spring_length = distance
	var v := Vector2((_target as CharacterBody3D).velocity.x, (_target as CharacterBody3D).velocity.z).length()
	camera.fov = lerpf(camera.fov, Settings.get_value("fov") + clampf(v - 5.0, 0.0, 3.0) * 2.4, 1.0 - exp(-delta * 4.0))
	_shake = maxf(_shake - delta * 2.2, 0.0)
	var t := Time.get_ticks_msec() * 0.001
	camera.rotation = Vector3(sin(t * 47.0), sin(t * 39.0 + 1.0), sin(t * 31.0 + 2.0) * 0.6) * _shake * _shake * 0.022
