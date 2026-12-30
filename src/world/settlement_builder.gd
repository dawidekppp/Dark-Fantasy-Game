class_name SettlementBuilder
extends RefCounted
## Lays out Hollowmere: a well in the middle, the player's shop facing it, homes around the square.

var _data: WorldData
var _root: Node3D
var _rot := 0.0


func _init(world: WorldData, root: Node3D) -> void:
	_data = world
	_root = root
	_rot = world.settlement_rot


## Local offset (metres, rotated with the settlement) to world x/z.
func _at(x: float, z: float) -> Vector2:
	var v := Vector2(x, z).rotated(-_rot)
	return Vector2(_data.settlement.x + v.x, _data.settlement.z + v.y)


## yaw is relative; models face local +Z.
func _put(id: StringName, x: float, z: float, yaw: float, sink := 0.0) -> Node3D:
	var p := _at(x, z)
	return PoiStreamer.spawn(_root, _data, id, p.x, p.y, _rot + yaw, 1.0, sink)


static func spawn_point(w: WorldData) -> Vector3:
	var v := Vector2(2.5, -5.0).rotated(-w.settlement_rot)
	var x := w.settlement.x + v.x
	var z := w.settlement.z + v.y
	return Vector3(x, w.height_at(x, z) + 0.3, z)


func build() -> void:
	_put(&"well", 0, 0, 0.3)
	_put(&"shop", 0, -19, 0.0)
	var homes := [[&"house_a", 19, -8], [&"house_b", 20, 9], [&"house_a", 5, 21], [&"house_b", -13, 18], [&"house_a", -22, 1]]
	for h: Array in homes:
		_put(h[0], h[1], h[2], atan2(-h[1], -h[2]))
	for l: Array in [[-6.5, -11.5, 2.6], [7.0, 4.5, 0.6], [-9.5, 7.5, 4.4], [12.5, -14.0, 3.6]]:
		var lamp := _put(&"lamp", l[0], l[1], l[2])
		var light := OmniLight3D.new()
		light.position = Vector3(0.62, 2.35, 0)
		light.light_color = Color(1.0, 0.62, 0.3)
		light.omni_range = 13.0
		light.omni_attenuation = 1.3
		light.light_energy = 0.0
		light.distance_fade_enabled = true
		light.distance_fade_begin = 140.0
		light.add_to_group("night_lights")
		light.set_meta("energy", 3.2)
		lamp.add_child(light)
	var porch := OmniLight3D.new()
	porch.position = Vector3(1.6, 2.7, 4.7)
	porch.light_color = Color(1.0, 0.6, 0.28)
	porch.omni_range = 10.0
	porch.light_energy = 0.0
	porch.add_to_group("night_lights")
	porch.set_meta("energy", 2.4)
	(_root.get_child(1) as Node3D).add_child(porch)
	_put(&"cart", 9.5, -13.5, 0.9)
	_put(&"camp", -13, -13, 0.8)
	for side in 2:
		for i in 9:
			var a := PI * (0.06 + side) + i * 0.098
			_put(&"fence", cos(a) * 31.0, sin(a) * 31.0, -a + PI * 0.5)
