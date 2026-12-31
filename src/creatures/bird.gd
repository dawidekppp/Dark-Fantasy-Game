class_name Bird
extends Node3D
## A bird of a flock. On the ground it pecks and hops; when someone comes close the whole flock takes off,
## circles and settles somewhere else.

enum State { GROUND, FLY, LAND }

var def: SpeciesDef
var data: WorldData
var eco: Ecosystem
var herd: Herd
var state := State.GROUND

var _model: Node3D
var _anim: AnimationPlayer
var _wings: Node3D
var _folded: Node3D
var _vel := Vector3.ZERO
var _spot := Vector3.ZERO
var _t := randf() * 5.0
var _air_time := 0.0
var _yaw := randf() * TAU
var _phase := randf() * TAU
var _voice := AudioStreamPlayer3D.new()


func setup(species: SpeciesDef, model: StringName, world: WorldData, ecosystem: Ecosystem, flock: Herd) -> void:
	def = species
	data = world
	eco = ecosystem
	herd = flock
	_model = (load("res://assets/models/creatures/%s.glb" % model) as PackedScene).instantiate()
	MaterialLibrary.apply(_model)
	add_child(_model)
	for mi: MeshInstance3D in _model.find_children("*", "MeshInstance3D", true, false):
		mi.visibility_range_end = 260.0
		mi.extra_cull_margin = 0.6
	_wings = _model.find_child("Wings", true, false)
	_folded = _model.find_child("Folded", true, false)
	_anim = _model.find_children("*", "AnimationPlayer", true, false)[0]
	BeingClips.prepare(_anim)
	_voice.bus = "Ambience"
	_voice.unit_size = 14.0
	_voice.max_distance = 180.0
	add_child(_voice)
	_show_wings(false)
	_anim.play("idle")
	_anim.seek(randf() * 3.0)
	_spot = position


func _show_wings(on: bool) -> void:
	_wings.visible = on
	_folded.visible = not on


func _process(delta: float) -> void:
	_t -= delta
	match state:
		State.GROUND: _on_ground(delta)
		State.FLY: _fly(delta)
		State.LAND: _land(delta)
	rotation.y = _yaw


func _on_ground(_delta: float) -> void:
	var p := eco.player
	if (p and eco.player_present and p.global_position.distance_to(global_position) < def.alarm * eco.player_noise) or eco.now < herd.alarm_until:
		if eco.now >= herd.alarm_until:
			herd.alarm(p.global_position, eco.now, 2.5)
		if _t < 0.4 or randf() < 0.1:
			_take_off()
		return
	if _t > 0.0:
		return
	_t = randf_range(0.8, 3.5)
	match randi() % 4:
		0:
			_yaw += randf_range(-1.2, 1.2)
			var to := global_position + Vector3(sin(_yaw), 0, cos(_yaw)) * 0.4
			to.y = _surface(to)
			_anim.play("walk")
			create_tween().tween_property(self, "global_position", to, 0.45)
			_t = 0.5
		1: _anim.play("idle", 0.2)
		_: _anim.play("graze", 0.2)
	if randf() < 0.05:
		_call()


func _surface(p: Vector3) -> float:
	var g := data.height_at(p.x, p.z)
	return maxf(g, data.water_level_at(p.x, p.z, g) - 0.05)


func _take_off() -> void:
	state = State.FLY
	_show_wings(true)
	_anim.play("fly", 0.1)
	_air_time = randf_range(9.0, 24.0)
	var away := (global_position - herd.alarm_from) * Vector3(1, 0, 1)
	_vel = away.normalized() * 4.0 + Vector3(randf_range(-1, 1), 4.5, randf_range(-1, 1))
	if randf() < 0.5:
		_call()


func _fly(delta: float) -> void:
	_air_time -= delta
	var c := herd.home
	var a := eco.now * 0.35 + _phase
	var r := 16.0 + 7.0 * sin(_phase * 3.0)
	var goal := Vector3(c.x + cos(a) * r, _surface(c) + 13.0 + 4.0 * sin(_phase * 5.0 + a * 0.7), c.z + sin(a) * r)
	_vel += ((goal - global_position).limit_length(12.0) * 0.9 - _vel * 0.75) * delta
	_vel = _vel.limit_length(11.0)
	_advance(delta)
	var gliding := _vel.y < -0.3 or fmod(eco.now + _phase, 5.0) > 3.4
	_anim.play("glide" if gliding else "fly", 0.3)
	if _air_time < 0.0 and (eco.player == null or eco.player.global_position.distance_to(herd.home) > def.alarm * 1.4):
		var q := herd.home + Vector3(randf_range(-7, 7), 0, randf_range(-7, 7))
		q.y = _surface(q)
		_spot = q
		state = State.LAND
	elif _air_time < -6.0:   # Someone stands at the old place: move the flock.
		var b := randf() * TAU
		herd.home += Vector3(cos(b), 0, sin(b)) * 30.0
		_air_time = 6.0


func _land(delta: float) -> void:
	var to := _spot - global_position
	_vel = _vel.lerp(to.limit_length(1.0) * clampf(to.length() * 0.9, 0.7, 7.0), 1.0 - exp(-delta * 2.5))
	_advance(delta)
	_anim.play("glide" if to.y < -4.0 else "fly", 0.25)
	if to.length() < 0.25:
		global_position = _spot
		state = State.GROUND
		_model.rotation = Vector3.ZERO
		_show_wings(false)
		_anim.play("idle", 0.1)
		_t = randf_range(1.0, 3.0)


func _advance(delta: float) -> void:
	global_position += _vel * delta
	var low := _surface(global_position) + 0.05
	global_position.y = maxf(global_position.y, low)
	var want := atan2(_vel.x, _vel.z)
	var turn := angle_difference(_yaw, want)
	_yaw += turn * (1.0 - exp(-delta * 4.0))
	_model.rotation = _model.rotation.lerp(Vector3(-atan2(_vel.y, 9.0) * 0.8, 0, clampf(-turn * 1.4, -0.8, 0.8)), 1.0 - exp(-delta * 4.0))


func _call() -> void:
	var path := "res://assets/audio/beasts/%s_call.wav" % def.voice
	if ResourceLoader.exists(path):
		_voice.stream = load(path)
		_voice.pitch_scale = randf_range(0.9, 1.12)
		_voice.play()
