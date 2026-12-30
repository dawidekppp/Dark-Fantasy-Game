class_name CustomerBody
extends Node3D
## Stand-in body for customers, built from the player's model with other colours. PLACEHOLDER for the villager models:
## CustomerFlow uses res://src/people/villager.gd instead as soon as that file exists. Both offer
## walk_to(point), stop(), face(point), play_gesture(name), signal arrived and the property busy.

signal arrived

var busy := true
var speed := 1.35
var ground := Callable()            ## func(global: Vector3) -> float, height to stand on.
var _model: Node3D
var _anim: CharacterAnimator
var _goal := Vector3.INF
var _look := Vector3.INF
var _yaw := 0.0
var _v := 0.0


static func create(look_seed: int, _role: StringName) -> CustomerBody:
	var b := CustomerBody.new()
	b._model = (load("res://assets/models/player.glb") as PackedScene).instantiate()
	MaterialLibrary.apply(b._model)
	b.add_child(b._model)
	b._anim = CharacterAnimator.new(b._model)
	var rng := RandomNumberGenerator.new()
	rng.seed = look_seed
	b.speed = rng.randf_range(1.15, 1.55)
	b._model.scale = Vector3.ONE * rng.randf_range(0.92, 1.05)
	var tint := {}
	for mi: MeshInstance3D in b._model.find_children("*", "MeshInstance3D", true, false):
		for i in mi.get_surface_override_material_count():
			var m := mi.get_surface_override_material(i)
			if m is StandardMaterial3D and (m as StandardMaterial3D).albedo_texture:
				if not tint.has(m):
					var c: StandardMaterial3D = m.duplicate()
					c.albedo_color = Color.from_hsv(rng.randf(), rng.randf_range(0.12, 0.45), rng.randf_range(0.18, 0.45))
					tint[m] = c
				mi.set_surface_override_material(i, tint[m])
	return b


func walk_to(p: Vector3) -> void:
	_goal = p
	_look = Vector3.INF


func stop() -> void:
	_goal = Vector3.INF


func face(p: Vector3) -> void:
	_look = p


func play_gesture(_name: StringName) -> void:
	pass


func _process(delta: float) -> void:
	var want := 0.0
	if _goal != Vector3.INF:
		var to := _goal - global_position
		to.y = 0.0
		if to.length() < 0.12:
			_goal = Vector3.INF
			arrived.emit()
		else:
			want = speed
			_yaw = lerp_angle(_yaw, atan2(to.x, to.z), 1.0 - exp(-delta * 9.0))
			global_position += to.normalized() * minf(_v * delta, to.length())
	elif _look != Vector3.INF:
		var to := _look - global_position
		_yaw = lerp_angle(_yaw, atan2(to.x, to.z), 1.0 - exp(-delta * 6.0))
	_v = lerpf(_v, want, 1.0 - exp(-delta * 7.0))
	if ground.is_valid():
		global_position.y = lerpf(global_position.y, ground.call(global_position), 1.0 - exp(-delta * 12.0))
	_model.rotation.y = _yaw
	_anim.update(delta, _v, 0.0, true, false, false, _model)
