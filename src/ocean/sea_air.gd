class_name SeaAir
extends RefCounted
## Places under the sea that hold air (caves). Everything that asks how deep the water is goes through level_at().

static var _pockets: Dictionary[int, Vector4] = {}   ## node id -> x, z, radius, height of the water inside
static var _floor: Dictionary[int, float] = {}


static func add(id: int, at: Vector3, radius: float, level: float) -> void:
	_pockets[id] = Vector4(at.x, at.z, radius, level)
	_floor[id] = at.y


static func remove(id: int) -> void:
	_pockets.erase(id)
	_floor.erase(id)


## The water surface that counts at a point: `open` unless the point lies in a cave with air.
static func level_at(p: Vector3, open: float) -> float:
	for id in _pockets:
		var k := _pockets[id]
		if Vector2(p.x - k.x, p.z - k.y).length_squared() < k.z * k.z and p.y > _floor[id] - 1.5 and p.y < k.w + 9.0:
			return k.w
	return open


static func inside(p: Vector3) -> bool:
	return level_at(p, INF) != INF
