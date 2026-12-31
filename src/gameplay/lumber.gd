class_name Lumber
extends Node3D
## Felling trees. One hotspot follows the player and sits on the nearest trunk in front of them.

const REACH := 2.7
const STROKES := 4

var game: Gameplay
var _spot: Hotspot
var _tree := {}
var _cuts := {}                    ## "chunk:slot" -> strokes so far
var _cache: Dictionary[Vector2i, PackedFloat32Array] = {}
var _timer := 0.0


func setup(g: Gameplay) -> void:
	game = g
	_spot = Hotspot.make(self, Vector3(1.0, 1.8, 1.0), Vector3(0, 1.0, 0), _prompt, _cut)
	_spot.hold = 0.9
	_spot.repeat = true
	_spot.tool = "hammer"
	_spot.position.y = -500.0
	g.world.changes.chunk_changed.connect(func(k: Vector2i) -> void: _cache.erase(k))


func trees_near(c: Vector2, r: float) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var size := VegetationStreamer.CHUNK
	for cz in range(floori((c.y - r) / size), floori((c.y + r) / size) + 1):
		for cx in range(floori((c.x - r) / size), floori((c.x + r) / size) + 1):
			var k := Vector2i(cx, cz)
			if not _cache.has(k):
				if _cache.size() > 12:
					_cache.clear()
				_cache[k] = game.world.vegetation.trees_in_chunk(k)
			var t := _cache[k]
			for q in range(0, t.size(), 8):
				if Vector2(t[q + 1] - c.x, t[q + 3] - c.y).length() < r:
					out.append({chunk = k, slot = int(t[q + 7]), at = Vector3(t[q + 1], t[q + 2], t[q + 3]), size = t[q + 5]})
	return out


func _physics_process(delta: float) -> void:
	_timer -= delta
	if game == null or not game.world.ready_to_play or _timer > 0.0:
		return
	_timer = 0.3
	var p := game.world.player.global_position
	var best := {}
	var near := REACH
	for t in trees_near(Vector2(p.x, p.z), REACH):
		var d := Vector2(t.at.x - p.x, t.at.z - p.z).length()
		if d < near:
			near = d
			best = t
	_tree = best
	_spot.global_position = best.at + (p - best.at).slide(Vector3.UP).limit_length(0.35) if not best.is_empty() else Vector3(p.x, -500, p.z)


func _key() -> String:
	return "%s:%d" % [_tree.chunk, _tree.slot]


func _prompt() -> String:
	if _tree.is_empty():
		return ""
	var n: int = _cuts.get(_key(), 0)
	return "Fell the tree" if n == 0 else "Fell the tree   %d%%" % (n * 100 / STROKES)


func _cut() -> void:
	if _tree.is_empty():
		return
	_cuts[_key()] = _cuts.get(_key(), 0) + 1
	game.sound(&"chop", _tree.at)
	if _cuts[_key()] < STROKES:
		return
	_cuts.erase(_key())
	var t := _tree
	_tree = {}
	_spot.position.y = -500.0
	_fall(t)
	game.world.changes.remove_slot(t.chunk, t.slot)
	game.world.vegetation.redo(Vector2(t.at.x, t.at.z), 1.0)
	game.count("felled")
	var logs := ItemStack.make(&"log", clampi(roundi(t.size * 4.0), 2, 6), 0.45)
	var home := game.world.at_home and Vector2(t.at.x, t.at.z).length() < 160.0
	if home:
		var n := game.property.yard.add(logs)
		if n > 0:
			game.ui.notice("Felled log x%d, dragged to the building yard" % n, &"log")
	if logs.count > 0:
		game.drop_stack(logs, t.at)


## The trunk that comes down, while the forest is redrawn without it.
func _fall(t: Dictionary) -> void:
	var data := game.world.vegetation.trees_model(t)
	if data == null:
		return
	add_child(data)
	data.global_position = t.at
	var away: Vector3 = (t.at - game.world.player.global_position).slide(Vector3.UP).normalized()
	var axis := Vector3.UP.cross(away).normalized()
	var from := data.quaternion
	var tw := create_tween()
	tw.tween_method(func(a: float) -> void: data.quaternion = Quaternion(axis, a) * from, 0.0, PI * 0.47, 1.7).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(func() -> void: game.sound(&"crate", t.at, 6.0))
	tw.tween_interval(1.2)
	tw.tween_callback(data.queue_free)
