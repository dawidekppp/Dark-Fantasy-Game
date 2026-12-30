class_name CharacterAnimator
extends RefCounted
## Procedural animation for the player rig. Stride length follows real ground speed, so feet do not skate.
## Rotations are given in model space (X = pitch, Y = yaw, Z = roll) and converted to bone space.

var _sk: Skeleton3D
var _bone := {}
var _parent_rest := {}
var _rest := {}
var _pose := {}
var _phase := 0.0
var _t := 0.0
var _move := 0.0
var _run := 0.0
var _air := 0.0
var _swim := 0.0
var _dive := 0.0


func _init(model: Node3D) -> void:
	_sk = model.find_children("*", "Skeleton3D", true, false)[0]
	for i in _sk.get_bone_count():
		var n := _sk.get_bone_name(i).replace(".", "_")
		_bone[n] = i
		var p := _sk.get_bone_parent(i)
		_parent_rest[n] = _sk.get_bone_global_rest(p).basis.get_rotation_quaternion() if p >= 0 else Quaternion.IDENTITY
		_rest[n] = _sk.get_bone_rest(i).basis.get_rotation_quaternion()
		_pose[n] = Vector3.ZERO


func _rot(n: String, v: Vector3) -> void:
	_pose[n] = v


func update(delta: float, speed: float, vy: float, on_floor: bool, swimming: bool, underwater: bool, model: Node3D) -> void:
	_t += delta
	var k := 1.0 - exp(-delta * 9.0)
	_move = lerpf(_move, clampf(speed / 1.6, 0.0, 1.0), k)
	_run = lerpf(_run, clampf((speed - 2.2) / 4.6, 0.0, 1.0), k)
	_air = lerpf(_air, 0.0 if on_floor or swimming else 1.0, 1.0 - exp(-delta * 7.0))
	_swim = lerpf(_swim, 1.0 if swimming else 0.0, 1.0 - exp(-delta * 5.0))
	_dive = lerpf(_dive, 1.0 if underwater or speed > 0.8 else 0.35, 1.0 - exp(-delta * 3.0))
	var stride := lerpf(1.45, 3.15, _run)
	if swimming:
		_phase += delta * lerpf(2.4, 4.6, clampf(speed / 3.0, 0.0, 1.0))
	else:
		_phase += speed * delta * TAU / stride
	_phase = fmod(_phase, TAU * 64.0)
	var breathe := sin(_t * 1.7)
	var m := _move * (1.0 - _air)
	var amp := lerpf(0.42, 0.82, _run) * m
	var knee := lerpf(0.75, 1.55, _run) * m
	for side: float in [1.0, -1.0]:
		var s := "L" if side > 0.0 else "R"
		var ph := _phase + (0.0 if side > 0.0 else PI)
		var swing := sin(ph)
		var lift := maxf(cos(ph + 0.25), 0.0)
		var thigh := Vector3(-swing * amp - 0.16 * _run * m, 0, 0)
		var shin := Vector3(0.05 + knee * lift + 0.18 * _run * m, 0, 0)
		var foot := Vector3(swing * amp * 0.35 - lift * 0.25 * m, 0, 0)
		var arm := Vector3(swing * lerpf(0.34, 0.72, _run) * m + 0.02 * breathe, 0, side * (0.05 + 0.07 * _run))
		var fore := Vector3(-0.16 - lerpf(0.12, 1.15, _run) * m, 0, 0)
		# Airborne: tuck the legs, spread the arms.
		var tuck := clampf(vy * 0.05, -0.3, 0.3)
		thigh = thigh.lerp(Vector3(-0.55 * (1.0 if side > 0.0 else 0.35) - tuck, 0, 0), _air)
		shin = shin.lerp(Vector3(0.85 if side > 0.0 else 0.45, 0, 0), _air)
		arm = arm.lerp(Vector3(-0.25, 0, side * 0.55), _air)
		fore = fore.lerp(Vector3(-0.6, 0, 0), _air)
		# Swimming: flutter kick and breaststroke.
		var st := sin(_phase)
		thigh = thigh.lerp(Vector3(sin(_phase * 2.0 + (0.0 if side > 0.0 else PI)) * 0.32, 0, 0), _swim)
		shin = shin.lerp(Vector3(0.25 + 0.2 * sin(_phase * 2.0 + side), 0, 0), _swim)
		foot = foot.lerp(Vector3(0.7, 0, 0), _swim)
		arm = arm.lerp(Vector3(lerpf(-0.9, -2.5, 0.5 + 0.5 * st), 0, side * (0.35 + 0.55 * (0.5 - 0.5 * cos(_phase)))), _swim)
		fore = fore.lerp(Vector3(-0.45 + 0.4 * st, 0, 0), _swim)
		_rot("thigh_" + s, thigh)
		_rot("shin_" + s, shin)
		_rot("foot_" + s, foot)
		_rot("arm_" + s, arm)
		_rot("forearm_" + s, fore)
		_rot("hand_" + s, Vector3(-0.1, 0, 0))
	var twist := sin(_phase) * lerpf(0.07, 0.15, _run) * m
	_rot("hips", Vector3(0.05 * _run, -twist, sin(_phase) * 0.025 * m))
	_rot("spine", Vector3(0.02 + 0.13 * _run * m + 0.012 * breathe, twist * 0.8, 0))
	_rot("chest", Vector3(0.03 + 0.06 * _run * m + 0.014 * breathe, twist, 0))
	_rot("head", Vector3(-0.04 - 0.16 * _run * m - 0.75 * _swim * _dive, -twist * 0.8 + sin(_t * 0.37) * 0.12 * (1.0 - m), 0))
	# Cloak trails with speed, lifts while falling and sways in the wind.
	var trail := 0.10 * m + 0.30 * _run * m + 0.35 * _air * clampf(-vy * 0.12, 0.0, 1.0)
	var sway := sin(_t * 2.1) * 0.02 + sin(_phase * 2.0) * 0.045 * m
	_rot("cloak1", Vector3(trail * 0.55 + sway, 0, sin(_phase) * 0.03 * m))
	_rot("cloak2", Vector3(trail * 0.6 + sway * 1.5, 0, sin(_phase - 0.6) * 0.05 * m))
	_rot("cloak3", Vector3(trail * 0.45 + sway * 2.0 - 0.05, 0, sin(_phase - 1.1) * 0.06 * m))
	for n: String in _pose:
		if _bone.has(n):
			var pr: Quaternion = _parent_rest[n]
			var q := Quaternion.from_euler(_pose[n])
			_sk.set_bone_pose_rotation(_bone[n], pr.inverse() * q * pr * _rest[n])
	var bob := absf(sin(_phase)) * lerpf(0.025, 0.06, _run) * m - 0.035 * _run * m
	model.position.y = bob + _swim * lerpf(0.0, 0.95, _dive)
	model.rotation.x = _swim * _dive * 1.32
	model.rotation.z = 0.0
