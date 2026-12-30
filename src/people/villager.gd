class_name Villager
extends CharacterBody3D
## One person in the world. Knows how to walk, stand, gesture and carry things; what to do is decided by others
## (Townsfolk for daily routines, the shop for customers). Set `busy` to take a person out of their routine.

signal arrived

const LAYER := 4 | 8                ## Physics layer bits: people, and things the player can look at.
const GRAVITY := 14.0

var look_seed := 0
var role := &"villager"
var person_name := ""
var look := {}
var busy := false
var data: WorldData                 ## Optional. Keeps feet on the ground where no collision is loaded.
var ground := Callable()            ## Optional func(global: Vector3) -> float. With it the person follows given points and ignores collision (shop customers).
var nav_map := RID()                ## Optional. Without it people walk in straight lines.
var walking := false
var pose := "idle"                  ## Clip played while standing: idle, sit, hammer, sweep, guard, ...
var carrying := ""                  ## "", "basket" or "sack" changes how they walk and stand.
var speed_scale := 1.0
var on_talk := Callable()           ## Called with the player when they speak to this person.
var on_deal := Callable()           ## Optional second thing to do with them, and its text.
var deal_text := Callable()

var _anim: AnimationPlayer
var _speeds: Dictionary[String, float] = {}
var _model: Node3D
var _cloak: CloakSway
var _path := PackedVector3Array()
var _step := 0
var _goal := Vector3.ZERO
var _yaw := 0.0
var _want_yaw := 0.0
var _stuck := 0.0
var _closest := INF                 ## Best distance to the current corner so far, and how long ago that was.
var _no_gain := 0.0
var _seen := true
var _gesture := ""
var _last := Vector3.ZERO
var _idle_timer := randf_range(4.0, 12.0)


static func create(seed_value: int, for_role := &"villager", props: Array[String] = []) -> Villager:
	var v := Villager.new()
	v.look_seed = seed_value
	v.role = for_role
	v.look = PersonLook.random(seed_value, for_role)
	v.person_name = PersonNames.pick(seed_value, v.look.woman)
	v._build(props)
	return v


func interact_prompt(_player: Node) -> String:
	return "Talk to %s" % person_name if on_talk.is_valid() and not busy and visible else ""


func interact(player: Player) -> void:
	if on_talk.is_valid():
		on_talk.call(player)


func interact_alt_prompt(_player: Node) -> String:
	return deal_text.call() if on_deal.is_valid() and not busy and visible else ""


func interact_alt(player: Player) -> void:
	if on_deal.is_valid():
		on_deal.call(player)


func _build(props: Array[String]) -> void:
	collision_layer = LAYER
	add_to_group("interactable")
	collision_mask = 1
	floor_max_angle = deg_to_rad(50.0)
	floor_snap_length = 0.5
	var shape := CapsuleShape3D.new()
	shape.radius = 0.26
	shape.height = 1.7
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.position.y = 0.88
	add_child(cs)
	var wanted: Array[String] = ["Prop_basket", "Prop_sack"]
	for p in props:
		wanted.append("Prop_" + p.trim_prefix("Prop_"))
	_model = PersonLook.build(look, wanted)
	add_child(_model)
	for mi: MeshInstance3D in _model.find_children("*", "MeshInstance3D", true, false):
		mi.visibility_range_end = 160.0
	_anim = _model.find_children("*", "AnimationPlayer", true, false)[0]
	_anim.playback_default_blend_time = 0.25
	_speeds = BeingClips.prepare(_anim)
	_anim.animation_finished.connect(func(_n: StringName) -> void: _gesture = "")
	if look.outfit == "Outfit_traveller":
		_cloak = CloakSway.new(_model.find_children("*", "Skeleton3D", true, false)[0])
	var seen := VisibleOnScreenNotifier3D.new()
	seen.aabb = AABB(Vector3(-0.8, -0.2, -0.8), Vector3(1.6, 2.4, 1.6))
	seen.screen_entered.connect(func() -> void: _set_seen(true))
	seen.screen_exited.connect(func() -> void: _set_seen(false))
	add_child(seen)
	_play(pose)
	_anim.seek(randf() * 3.0)


## Places the person without walking.
func place(p: Vector3, yaw := 0.0) -> void:
	position = p
	_yaw = yaw
	_want_yaw = yaw
	_model.rotation.y = yaw
	walking = false
	velocity = Vector3.ZERO
	_last = p


## Walks to a point and emits `arrived`. The route avoids walls when a navigation map is set.
func walk_to(point: Vector3) -> void:
	_goal = point
	_gesture = ""
	_path = PackedVector3Array()
	if nav_map.is_valid():
		_path = NavigationServer3D.map_get_path(nav_map, global_position, point, true)
	if _path.size() < 2 or _path[-1].distance_to(point) > 2.5:
		_path = PackedVector3Array([global_position, point])
	_step = 1
	_stuck = 0.0
	_closest = INF
	_no_gain = 0.0
	walking = true


func stop() -> void:
	walking = false


func face(point: Vector3) -> void:
	var d := point - global_position
	if Vector2(d.x, d.z).length() > 0.05:
		_want_yaw = atan2(d.x, d.z)


func face_yaw(yaw: float) -> void:
	_want_yaw = yaw


func facing() -> float:
	return _yaw


## Plays a clip on top of standing: talk, reach, pickup, nod, refuse, wave, think, cower, ...
## Looping gestures last until `end_gesture`, a walk or another gesture.
func play_gesture(clip: String) -> void:
	if clip == "carry":
		carry("basket")
		return
	if not _speeds.has(clip):
		push_warning("Unknown gesture '%s'" % clip)
		return
	_gesture = clip
	_anim.play(clip)
	_anim.seek(0.0)


func end_gesture() -> void:
	_gesture = ""


## Shows a carried load: "basket", "sack" or "" for empty hands.
func carry(what: String) -> void:
	carrying = what
	for p: String in ["basket", "sack"]:
		var n := _model.find_child("Prop_" + p, true, false) as Node3D
		if n:
			n.visible = p == what


## Shows a tool in the right hand. It must be one of the props given to create().
func hold(tool: String) -> void:
	for n: Node3D in _model.find_children("Prop_*", "MeshInstance3D", true, false):
		if not n.name in [&"Prop_basket", &"Prop_sack"]:
			n.visible = n.name == "Prop_" + tool


## World position of a hand, for goods that are handed over.
func hand_position(left := false) -> Vector3:
	var sk: Skeleton3D = _model.find_children("*", "Skeleton3D", true, false)[0]
	var b := sk.find_bone("hand_L" if left else "hand_R")
	if b < 0:
		b = sk.find_bone("hand.L" if left else "hand.R")
	return sk.global_transform * sk.get_bone_global_pose(b).origin


func _set_seen(on: bool) -> void:
	_seen = on
	_anim.active = on   # People behind the camera keep moving but are not animated.


func _physics_process(delta: float) -> void:
	var flat := Vector3.ZERO
	if walking:
		flat = _follow(delta)
	velocity.x = flat.x
	velocity.z = flat.z
	var cam := get_viewport().get_camera_3d()
	var near := cam == null or cam.global_position.distance_squared_to(global_position) < 2500.0
	if ground.is_valid():
		var q := global_position + flat * delta
		q.y = lerpf(q.y, ground.call(q), 1.0 - exp(-delta * 12.0))
		global_position = q
	elif near or data == null:
		velocity.y = 0.0 if is_on_floor() else maxf(velocity.y - GRAVITY * delta, -12.0)
		if walking or not is_on_floor():
			move_and_slide()
		if data and global_position.y < data.height_at(global_position.x, global_position.z) - 0.6:
			global_position.y = data.height_at(global_position.x, global_position.z) + 0.05
			velocity = Vector3.ZERO
	elif walking:
		var p := global_position + flat * delta
		global_position = Vector3(p.x, maxf(data.height_at(p.x, p.z), move_toward(p.y, _path[mini(_step, _path.size() - 1)].y, delta)), p.z)
	var before := _yaw
	_yaw = lerp_angle(_yaw, _want_yaw, 1.0 - exp(-delta * 7.0))
	_model.rotation.y = _yaw
	_animate(delta, flat.length())
	if _cloak and _seen:
		_cloak.update(delta, flat.length(), angle_difference(before, _yaw) / delta, 0.0)


func _follow(delta: float) -> Vector3:
	var to := _path[_step] - global_position
	to.y = 0.0
	while to.length() < (0.45 if _step < _path.size() - 1 else 0.12):
		_step += 1
		_closest = INF
		_no_gain = 0.0
		if _step >= _path.size():
			walking = false
			arrived.emit()
			return Vector3.ZERO
		to = _path[_step] - global_position
		to.y = 0.0
	# Someone or something in the way: sidestep, then give up on this corner.
	var moved := Vector2(global_position.x - _last.x, global_position.z - _last.z).length()
	_last = global_position
	_stuck = _stuck + delta if moved < walk_speed() * delta * 0.25 else maxf(_stuck - delta * 2.0, 0.0)
	var dir := to.normalized()
	if _stuck > 0.6:
		dir = dir.rotated(Vector3.UP, 1.1 if look_seed % 2 == 0 else -1.1)
	_no_gain += delta
	if to.length() < _closest - 0.05:
		_closest = to.length()
		_no_gain = 0.0
	if _no_gain > 3.5:
		_stuck = 0.0
		_no_gain = 0.0
		global_position = _path[_step] + Vector3(0, 0.1, 0)
	_want_yaw = atan2(dir.x, dir.z)
	return dir * walk_speed() * clampf(1.2 - absf(angle_difference(_yaw, _want_yaw)) * 0.7, 0.15, 1.0)


func walk_speed() -> float:
	return _speeds[_walk_clip()] * look.height * speed_scale


func _walk_clip() -> String:
	match carrying:
		"basket": return "carry_walk"
		"sack": return "sack_walk"
	return "run" if speed_scale > 2.0 else look.walk


func _animate(delta: float, speed: float) -> void:
	if speed > 0.15:
		var clip := _walk_clip()
		_play(clip)
		_anim.speed_scale = clampf(speed / maxf(_speeds[clip] * look.height, 0.1), 0.4, 1.8)
		return
	_anim.speed_scale = 1.0
	if _gesture != "":
		return
	var stand := pose
	if carrying == "basket":
		stand = "carry_idle"
	elif carrying == "sack":
		stand = "sack_idle"
	elif pose == "idle":
		_idle_timer -= delta
		if _idle_timer < 0.0:
			_idle_timer = randf_range(9.0, 20.0)
		stand = "idle_look" if _idle_timer < 6.0 else "idle"
	_play(stand)


func _play(clip: String) -> void:
	if _anim.current_animation != clip:
		_anim.play(clip)
