class_name PlayerAnimator
extends RefCounted
## Picks and blends the baked clips for the player: gaits follow the real ground speed, actions play on top.

var model: Node3D
var skeleton: Skeleton3D
var _anim: AnimationPlayer
var _speeds: Dictionary[String, float] = {}
var _cloak: CloakSway
var _action := ""
var _action_left := 0.0
var _idle := 0.0
var _last_yaw := 0.0
var _air := 0.0
var _swim_pitch := 0.0


func _init(body: Node3D) -> void:
	model = body
	skeleton = body.find_children("*", "Skeleton3D", true, false)[0]
	_anim = body.find_children("*", "AnimationPlayer", true, false)[0]
	_anim.playback_default_blend_time = 0.2
	_speeds = BeingClips.prepare(_anim)
	_cloak = CloakSway.new(skeleton)
	_anim.play("idle")


## Plays an action clip. Looping clips (chop, stir, hammer) need `seconds`. Returns its length.
func action(clip: String, seconds := 0.0, rate := 1.0) -> float:
	if not _speeds.has(clip):
		return 0.0
	_action = clip
	_action_left = seconds if seconds > 0.0 else _anim.get_animation(clip).length / rate
	_anim.speed_scale = rate
	_anim.play(clip, 0.1)
	_anim.seek(0.0)
	return _action_left


func cancel() -> void:
	_action = ""


func current_action() -> String:
	return _action


func update(delta: float, speed: float, fall: float, on_floor: bool, swimming: bool, yaw: float, stand: String) -> void:
	_cloak.update(delta, speed, angle_difference(_last_yaw, yaw) / maxf(delta, 0.001), fall if not swimming else 0.0)
	_last_yaw = yaw
	_air = 0.0 if on_floor else _air + delta
	if _action != "":
		_action_left -= delta
		if _action_left > 0.0:
			return
		_action = ""
		if _anim.current_animation == "die":
			return
	if swimming:
		_moving("swim" if speed > 0.45 else "tread", speed)
	elif _air > 0.12:
		_anim.speed_scale = 1.0
		_play("air")
	elif speed > 0.25:
		if stand.begins_with("carry") or stand.begins_with("sack"):
			_moving(stand.get_slice("_", 0) + "_walk", speed)
		else:
			_moving("walk" if speed < 2.7 else ("run" if speed < 5.9 else "sprint"), speed)
	else:
		_anim.speed_scale = 1.0
		_idle += delta
		if stand == "idle" and fmod(_idle, 21.0) > 15.0:
			stand = "idle_look"
		_play(stand)
		return
	_idle = 0.0


func _moving(clip: String, speed: float) -> void:
	if _anim.current_animation != clip:
		# Keep the stride phase when changing gait, so the feet do not jump.
		var phase := -1.0
		if _anim.is_playing() and _speeds.get(_anim.current_animation, 0.0) > 0.0:
			phase = _anim.current_animation_position / _anim.current_animation_length
		_anim.play(clip)
		if phase >= 0.0:
			_anim.seek(phase * _anim.current_animation_length)
	_anim.speed_scale = clampf(speed / maxf(_speeds[clip], 0.5), 0.55, 1.7) if _speeds[clip] > 0.0 else 1.0


func _play(clip: String) -> void:
	if _anim.current_animation != clip:
		_anim.play(clip)
