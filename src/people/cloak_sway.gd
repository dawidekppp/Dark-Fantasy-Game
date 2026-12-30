class_name CloakSway
extends RefCounted
## Loose secondary motion for the three cloak bones: trails behind speed, lifts in a fall and moves in the wind.

var _sk: Skeleton3D
var _bones := PackedInt32Array()
var _t := randf() * 10.0
var _trail := 0.0
var _side := 0.0


func _init(skeleton: Skeleton3D) -> void:
	_sk = skeleton
	for n: String in ["cloak1", "cloak2", "cloak3"]:
		_bones.append(_sk.find_bone(n))


## `turn` is the change of heading in rad/s, `fall` the downward speed.
func update(delta: float, speed: float, turn: float, fall: float) -> void:
	_t += delta * (1.0 + speed * 0.35)
	_trail = lerpf(_trail, clampf(speed * 0.075 + maxf(fall, 0.0) * 0.06, 0.0, 0.75), 1.0 - exp(-delta * 5.0))
	_side = lerpf(_side, clampf(-turn * 0.05, -0.25, 0.25), 1.0 - exp(-delta * 4.0))
	for i in 3:
		var a: float = _trail * [0.5, 0.65, 0.5][i] + sin(_t * 2.1 - i * 0.7) * (0.012 + 0.012 * i + _trail * 0.05)
		var b := _bones[i]
		var parent := _sk.get_bone_parent(b)
		var pr := _sk.get_bone_global_rest(parent).basis.get_rotation_quaternion()
		var q := Quaternion.from_euler(Vector3(a, 0.0, _side + sin(_t * 1.3 - i * 0.6) * 0.02))
		_sk.set_bone_pose_rotation(b, pr.inverse() * q * pr * _sk.get_bone_rest(b).basis.get_rotation_quaternion())
