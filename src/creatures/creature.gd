class_name Creature
extends CharacterBody3D
## The body of one animal or monster: movement, animation, health, strikes and the carcass it leaves.
## Decisions come from CreatureBrain, which sets `gait`, `heading` and calls strike() and play_once().

signal died(creature: Creature)

const LAYER := 8
const GRAVITY := 16.0
const CARCASS_SECONDS := 420.0

var def: SpeciesDef
var data: WorldData
var eco: Ecosystem
var herd: Herd
var brain: CreatureBrain
var health := 1.0
var dead := false
var butchered := false
var gait := &"stand"               ## stand, walk, stalk or run
var heading := Vector3.FORWARD     ## Wanted direction, flat and normalised.
var stance := "idle"               ## Clip while standing: idle, graze, alert, hide
var size := 1.0
var yaw := 0.0
var depth := 0.0                   ## Water above the feet.
var speed := 0.0

var _model: Node3D
var _anim: AnimationPlayer
var _speeds: Dictionary[String, float] = {}
var _meshes: Array[MeshInstance3D] = []
var _once := ""
var _strike_at := -1.0
var _strike_target: Node3D
var _cooldown := 0.0
var _flash := 0.0
var _tilt := Vector3.UP
var _near := false
var _seen := true                  ## On screen, so the animation is worth playing.
var lod: CreatureLod
var _step := 0.0
var _winded := 0.0                 ## Seconds of running; prey slows down after a while.
var _dead_time := 0.0
var _voice: AudioStreamPlayer3D
var _voice_wait := randf_range(5.0, 30.0)


func setup(species: SpeciesDef, model: StringName, world: WorldData, ecosystem: Ecosystem, group: Herd, scale_factor: float) -> void:
	def = species
	data = world
	eco = ecosystem
	herd = group
	size = scale_factor
	health = def.health * size
	collision_layer = LAYER
	collision_mask = 1 | 2
	floor_max_angle = deg_to_rad(52.0)
	floor_snap_length = 0.6
	var shape := CapsuleShape3D.new()
	shape.radius = def.radius * size
	shape.height = maxf(def.height * 0.95, def.radius * 2.0) * size
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.position.y = shape.height * 0.5 + 0.03
	add_child(cs)
	_model = (load("res://assets/models/creatures/%s.glb" % model) as PackedScene).instantiate()
	MaterialLibrary.apply(_model)
	_model.scale = Vector3.ONE * size * def.model_scale
	add_child(_model)
	lod = CreatureLod.new(def.height)
	for mi: MeshInstance3D in _model.find_children("*", "MeshInstance3D", true, false):
		mi.visibility_range_end = CreatureLod.draw_distance(def.height)
		mi.extra_cull_margin = def.height
		_meshes.append(mi)
	_light_body()
	_anim = _model.find_children("*", "AnimationPlayer", true, false)[0]
	_anim.playback_default_blend_time = 0.22
	CreatureLod.manual(_anim)
	_speeds = BeingClips.prepare(_anim)
	_anim.animation_finished.connect(_on_clip_done)
	var seen := VisibleOnScreenNotifier3D.new()
	var r := def.height * 1.3 * size
	seen.aabb = AABB(Vector3(-r, -0.3, -r), Vector3(r * 2.0, r * 1.6, r * 2.0))
	seen.screen_entered.connect(func() -> void: _seen = true)
	seen.screen_exited.connect(func() -> void: _seen = false)
	add_child(seen)
	if def.voice != &"":
		_voice = AudioStreamPlayer3D.new()
		_voice.bus = "Ambience"
		_voice.unit_size = 9.0 + def.height * 5.0
		_voice.max_distance = 160.0 + def.height * 60.0
		_voice.position.y = def.height
		add_child(_voice)
	brain = CreatureBrain.new(self)
	_play("idle")
	_anim.seek(randf() * 3.0)


## Models with a second mesh called Far show that one from a distance.
func _light_body() -> void:
	var far: Node = _model.find_child("Far*", true, false)
	if far == null:
		return
	var change := clampf(def.height * 11.0, 40.0, 190.0)
	for mi in _meshes:
		if mi == far:
			mi.visibility_range_begin = change
		else:
			mi.visibility_range_end = change


func has_clip(clip: String) -> bool:
	return _speeds.has(clip)


func natural_speed(clip: String) -> float:
	return _speeds.get(clip, 0.0) * size * def.model_scale * (def.run_factor if clip == "run" else def.walk_factor)


func radius() -> float:
	return def.radius * size


## Closest point of the body's middle line, and its half thickness there. Long sea creatures override both.
func nearest_point(_p: Vector3) -> Vector3:
	return global_position + Vector3(0, def.height * 0.5 * size, 0)


func girth() -> float:
	return radius()


## Where and how wide a blow can touch it. Giants answer with their nearest foot.
func hit_point(_from: Vector3) -> Vector3:
	return global_position


func hit_radius() -> float:
	return radius()


func can_be_hit() -> bool:
	return true


func forward() -> Vector3:
	return Vector3(sin(yaw), 0, cos(yaw))


func is_acting() -> bool:
	return _once != ""


func place(p: Vector3, facing: float) -> void:
	position = p
	yaw = facing
	heading = forward()
	_model.rotation.y = yaw


# ---------------------------------------------------------------- movement

func _physics_process(delta: float) -> void:
	delta = lod.step(delta, global_position.distance_to(eco.focus))
	lod.animate(_anim, _seen or dead or _once != "")
	if delta <= 0.0:
		return
	_near = lod.level == CreatureLod.Level.NEAR
	if dead:
		_rest(delta)
		return
	var dt := lod.thought()
	if dt > 0.0:
		brain.think(dt)
	if lod.level == CreatureLod.Level.ASLEEP:
		return
	_cooldown -= delta
	if _strike_at >= 0.0:
		_strike_at -= delta
		if _strike_at < 0.0:
			_land_strike()
	_move(delta)
	_animate(delta)


func _move(delta: float) -> void:
	var p := global_position
	var ground := data.height_at(p.x, p.z)
	depth = data.water_level_at(p.x, p.z, ground) - p.y
	var clip := _gait_clip()
	var want := natural_speed(clip) if clip != "" else 0.0
	if def.temper == SpeciesDef.Temper.TIMID:
		_winded = clampf(_winded + (delta if gait == &"run" else -delta * 1.5), 0.0, 14.0)
		want *= 1.0 - 0.36 * smoothstep(4.0, 9.0, _winded)
	if _once == "attack":
		want = natural_speed("run") * 0.25 if _strike_at > 0.0 else 0.0
	elif _once != "":
		want = 0.0
	if depth > def.height * 0.4 and not def.swims:
		want = minf(want, 1.8)
	var turn := def.turn_rate * (1.0 if speed < 2.0 else 0.8) * delta
	if _once == "" or _once == "attack":
		var target := atan2(heading.x, heading.z)
		var off := angle_difference(yaw, target)
		yaw = wrapf(yaw + clampf(off, -turn, turn) * (0.35 if _once == "attack" else 1.0), -PI, PI)
		if absf(off) > 1.2:   # Heavy animals slow down to turn round.
			want *= 0.45
	speed = move_toward(speed, want, delta * maxf(want, 3.0) * (2.2 if def.radius < 0.6 else 0.9))
	var v := forward() * speed
	var floating := (depth > def.height * 0.65) or (def.swims and depth > 0.9)
	if _near and not floating:
		velocity = Vector3(v.x, 0.0 if is_on_floor() else maxf(velocity.y - GRAVITY * delta, -25.0), v.z)
		move_and_slide()
		if global_position.y < ground - 0.5:
			global_position.y = ground + 0.05
			velocity = Vector3.ZERO
	else:
		p += v * delta
		ground = data.height_at(p.x, p.z)
		var level := data.water_level_at(p.x, p.z, ground)
		var rest_y := maxf(ground, level - (0.42 if def.swims else def.height * 0.7))
		global_position = Vector3(p.x, lerpf(p.y, rest_y, clampf(delta * 8.0, 0.0, 1.0)) if absf(p.y - rest_y) < 4.0 else rest_y, p.z)
		velocity = Vector3.ZERO
	var n := Vector3.UP
	if not floating and def.height > 0.2:
		n = data.normal_at(p.x, p.z, maxf(def.radius * 1.6, 0.4))
		n = n.lerp(Vector3.UP, 0.75 if def.id == &"hollow" else 0.1).normalized()
	_tilt = _tilt.lerp(n, clampf(delta * 5.0, 0.0, 1.0)).normalized()
	_model.basis = (Basis(Quaternion(Vector3.UP, _tilt)) * Basis(Vector3.UP, yaw)).scaled(Vector3.ONE * size * def.model_scale)


func _gait_clip() -> String:
	match gait:
		&"walk": return "walk"
		&"stalk": return "stalk" if has_clip("stalk") else "walk"
		&"run": return "run"
	return ""


func _animate(delta: float) -> void:
	_flash = maxf(_flash - delta * 4.0, 0.0)
	if _flash > 0.0 or _meshes[0].has_meta("lit"):
		for mi in _meshes:
			mi.set_instance_shader_parameter("flash", _flash)
		if _flash > 0.0:
			_meshes[0].set_meta("lit", true)
		else:
			_meshes[0].remove_meta("lit")
	if _voice and def.voice != &"":
		_voice_wait -= delta
		if _voice_wait < 0.0:
			_voice_wait = randf_range(14.0, 45.0)
			if gait != &"run" and stance != "hide":
				say("call", -8.0)
	if speed > 0.12 and def.footfall > 0.0:
		_step += speed * delta
		if _step > def.height * 0.55:
			_step = 0.0
			eco.heavy_step.emit(global_position, def.footfall * (1.5 if gait == &"run" else 1.0))
	if _once != "":
		return
	if speed > 0.12:
		var clip := "swim" if has_clip("swim") and depth > 0.9 else ("run" if speed > lerpf(natural_speed("walk"), natural_speed("run"), 0.3) else ("stalk" if gait == &"stalk" and has_clip("stalk") else "walk"))
		_play(clip)
		_anim.speed_scale = clampf(speed / maxf(natural_speed(clip), 0.05), 0.35, 1.8)
	else:
		_anim.speed_scale = 1.0
		_play(stance if has_clip(stance) else "idle")


func _play(clip: String) -> void:
	if _anim.current_animation != clip:
		_anim.play(clip)


## Plays a single clip (roar, howl, attack, hurt). Movement stops until it ends.
func play_once(clip: String) -> void:
	if dead or not has_clip(clip):
		return
	_once = clip
	_anim.speed_scale = 1.0
	_anim.play(clip, 0.12)
	_anim.seek(0.0)
	# Off-screen players may never report the end, so a timer backs it up.
	get_tree().create_timer(_anim.get_animation(clip).length + 0.1, false).timeout.connect(_on_clip_done.bind(StringName(clip)))


func _on_clip_done(clip: StringName) -> void:
	if _once == clip and not dead:
		_once = ""


## Plays one of the species' sounds: call, warn, attack, hurt.
func say(kind: String, db := 0.0) -> void:
	if _voice == null:
		return
	var path := "res://assets/audio/beasts/%s_%s.wav" % [def.voice, kind]
	if not ResourceLoader.exists(path):
		return
	_voice.stream = load(path)
	_voice.volume_db = db
	_voice.pitch_scale = def.voice_pitch * randf_range(0.92, 1.08) / sqrt(size)
	_voice.play()


# ---------------------------------------------------------------- fighting

func can_strike() -> bool:
	return _cooldown <= 0.0 and _once == "" and def.damage > 0.0


func strike(target: Node3D) -> void:
	_cooldown = def.cooldown * randf_range(0.9, 1.3)
	_strike_target = target
	play_once("attack")
	_strike_at = _anim.get_animation("attack").length * def.strike_time
	say("attack")


func _land_strike() -> void:
	if not is_instance_valid(_strike_target):
		return
	var to := _strike_target.global_position - global_position
	var flat := Vector3(to.x, 0, to.z)
	var gap: float = flat.length() - radius() - (_strike_target.radius() if _strike_target is Creature else 0.3)
	if gap > def.reach * size or absf(to.y) > def.height * size + 1.4 or flat.normalized().dot(forward()) < 0.45:
		return
	if _strike_target is Creature:
		(_strike_target as Creature).take_hit(def.damage * size, self)
	elif _strike_target is Player:
		var hit := (_strike_target as Player).take_hit(def.damage * size, global_position, "Killed by a %s" % def.title.to_lower() if not def.title.begins_with("The ") else "%s took you" % def.title)
		if hit and def.venom > 0.0:
			(_strike_target.get_parent() as World).gameplay.tonics.poison(def.venom)


func take_hit(amount: float, from: Node3D) -> void:
	if dead:
		return
	health -= amount
	_flash = 1.0
	if health <= 0.0:
		_die()
		return
	brain.on_hurt(from)
	if amount > def.health * size * 0.12 and _once != "attack":
		play_once("hurt")
	say("hurt")


func _die() -> void:
	dead = true
	health = 0.0
	_strike_at = -1.0
	_anim.speed_scale = 1.0
	_anim.play("die", 0.15)
	say("hurt", -2.0)
	set_deferred("collision_mask", 1)
	add_to_group("interactable")
	died.emit(self)


## A carcass stays on the ground until it is butchered or old.
func _rest(delta: float) -> void:
	_dead_time += delta
	_flash = maxf(_flash - delta * 4.0, 0.0)
	for mi in _meshes:
		mi.set_instance_shader_parameter("flash", _flash)
	var ground := data.height_at(global_position.x, global_position.z)
	if global_position.y > ground + 0.02:
		global_position.y = maxf(global_position.y - delta * 5.0, ground)
	if (_dead_time > CARCASS_SECONDS or butchered) and _dead_time > 1.5:
		var away := global_position.distance_to(eco.focus)
		if butchered or away > 40.0:
			_model.position.y -= delta * 0.35
			if _model.position.y < -def.height * size:
				queue_free()


func interact_prompt(_player: Node) -> String:
	if butchered or not dead:
		return ""
	return ("Pluck the %s" if def.temper == SpeciesDef.Temper.BIRD else "Butcher the %s") % def.title.trim_prefix("The ").to_lower()


func interact_hold() -> float:
	return clampf(0.6 + def.radius, 0.8, 2.2)


func interact_visual() -> Node3D:
	return _model


func interact(player: Player) -> void:
	if not dead or butchered:
		return
	butchered = true
	remove_from_group("interactable")
	player.play_action("pickup")
	eco.butcher(self)
