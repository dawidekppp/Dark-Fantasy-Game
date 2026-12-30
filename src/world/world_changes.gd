class_name WorldChanges
extends RefCounted
## Player-made differences from the generated world. Only these are saved; everything else comes from the seed.
## Readers on worker threads get copies, writers run on the main thread.

signal chunk_changed(chunk: Vector2i)

var _removed: Dictionary[Vector2i, PackedInt32Array] = {}
var _mutex := Mutex.new()


func removed_in(chunk: Vector2i) -> PackedInt32Array:
	_mutex.lock()
	var r: PackedInt32Array = _removed.get(chunk, PackedInt32Array()).duplicate()
	_mutex.unlock()
	return r


func remove_slot(chunk: Vector2i, slot: int) -> void:
	_mutex.lock()
	var list: PackedInt32Array = _removed.get(chunk, PackedInt32Array())
	if not list.has(slot):
		list.append(slot)
	_removed[chunk] = list
	_mutex.unlock()
	chunk_changed.emit(chunk)


func to_dict() -> Dictionary:
	var d := {}
	for k in _removed:
		d["%d,%d" % [k.x, k.y]] = Array(_removed[k])
	return {removed = d}


func from_dict(d: Dictionary) -> void:
	_removed.clear()
	for k: String in d.get("removed", {}):
		_removed[Vector2i(int(k.get_slice(",", 0)), int(k.get_slice(",", 1)))] = PackedInt32Array(d.removed[k])
