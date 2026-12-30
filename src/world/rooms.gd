class_name Rooms
extends RefCounted
## Registry of indoor spaces. Used for lighting, the camera, sound and shelter from the weather.

static var _all: Array[RoomVolume] = []


static func add(v: RoomVolume) -> void:
	_all.append(v)


static func remove(v: RoomVolume) -> void:
	_all.erase(v)


## {kind, volume} of the room around a point, or an empty dictionary outdoors.
static func at(p: Vector3) -> Dictionary:
	for v in _all:
		if v.global_position.distance_squared_to(p) < 900.0 and v.holds(p):
			return {kind = v.kind, volume = v}
	return {}


## How much daylight reaches rooms, 0..1.
static func set_daylight(amount: float) -> void:
	for v in _all:
		v.set_daylight(amount)
