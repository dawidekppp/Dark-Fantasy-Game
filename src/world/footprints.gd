class_name Footprints
extends RefCounted
## Ground covered by buildings, paving and caves, where no grass may grow. Filled on the main thread, read by the grass jobs.

static var _list: Dictionary[Vector2i, PackedFloat32Array] = {}   ## x, z, cos, sin, half width, half depth
static var _lock := Mutex.new()


static func clear() -> void:
	_lock.lock()
	_list.clear()
	_lock.unlock()


## Registers the outline of a model, `trim` metres smaller than its bounding box to leave out the eaves.
static func add(xform: Transform3D, box: AABB, trim: float) -> void:
	var mid := xform * box.get_center()
	var x := xform.basis.x
	var size := x.length()
	var f := PackedFloat32Array([mid.x, mid.z, x.x / size, x.z / size, box.size.x * size * 0.5 - trim, box.size.z * size * 0.5 - trim])
	_lock.lock()
	_list[Vector2i(roundi(mid.x), roundi(mid.z))] = f
	_lock.unlock()


## Forgets what stood around p, so that grass comes back.
static func drop(p: Vector3, r := 1.5) -> void:
	_lock.lock()
	for k: Vector2i in _list.keys():
		if Vector2(k).distance_to(Vector2(p.x, p.z)) < r + 0.7:
			_list.erase(k)
	_lock.unlock()


static func near(x: float, z: float, r: float) -> Array[PackedFloat32Array]:
	var out: Array[PackedFloat32Array] = []
	_lock.lock()
	for f: PackedFloat32Array in _list.values():
		if absf(f[0] - x) < r + 16.0 and absf(f[1] - z) < r + 16.0:
			out.append(f)
	_lock.unlock()
	return out


static func covers(list: Array[PackedFloat32Array], x: float, z: float) -> bool:
	for f in list:
		var dx := x - f[0]
		var dz := z - f[1]
		if absf(dx * f[2] + dz * f[3]) < f[4] and absf(dz * f[2] - dx * f[3]) < f[5]:
			return true
	return false
