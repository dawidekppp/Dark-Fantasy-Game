class_name Boats
extends Node3D
## One boat at every landing and hamlet. They stay where the player leaves them.

const RANGE := 460.0

var game: Gameplay
var _spots: Dictionary[String, Transform3D] = {}
var _live: Dictionary[String, Boat] = {}
var _saved: Dictionary[String, Dictionary] = {}
var _timer := 0.0


func setup(g: Gameplay) -> void:
	game = g
	for p in g.world.data.pois:
		if p.type == "landing":
			_find_spot(p, 0.0, 0.0, 4.6)
		elif p.type == "hamlet":
			_find_spot(p, 3.0, 16.0, 5.6)


## Follows the jetty's line out to where the water starts and lies alongside it.
func _find_spot(p: Dictionary, x: float, z0: float, out: float) -> void:
	var d := g_data()
	for i in 220:
		var z := z0 + i
		var q := Vector2(p.x, p.z) + Vector2(x, z).rotated(-p.rot)
		var h := d.height_at(q.x, q.y)
		if d.water_level_at(q.x, q.y, h) > h + 0.02:
			for k in 14:
				var at := Vector2(p.x, p.z) + Vector2(x + 2.0, z + out + k).rotated(-p.rot)
				var deep := d.height_at(at.x, at.y)
				var level := d.water_level_at(at.x, at.y, deep)
				if level - deep > Boat.DRAUGHT + 0.15:
					_spots["boat_" + p.id] = Transform3D(Basis(Vector3.UP, p.rot), Vector3(at.x, level, at.y))
					return
			return


func g_data() -> WorldData:
	return game.world.data


func _process(delta: float) -> void:
	_timer -= delta
	if game == null or _timer > 0.0:
		return
	_timer = 0.8
	var f := game.world.player.global_position
	for id in _spots:
		var at: Vector3 = _spots[id].origin
		if _live.has(id):
			at = _live[id].global_position
		elif _saved.has(id):
			at = Vector3(_saved[id].x, _saved[id].y, _saved[id].z)
		var away := Vector2(at.x - f.x, at.z - f.z).length()
		if away < RANGE and not _live.has(id):
			fetch(id)
		elif away > RANGE + 80.0 and _live.has(id) and not _live[id].rowed:
			if _live[id].moved or not _live[id].cargo.stacks.is_empty():
				_saved[id] = _live[id].to_dict()
			_live[id].queue_free()
			_live.erase(id)


## The boat as a node, created when needed.
func fetch(id: String) -> Boat:
	if not _live.has(id):
		var b := Boat.new()
		add_child(b)
		b.setup(game, id)
		b.global_transform = _spots[id]
		if _saved.has(id):
			b.from_dict(_saved[id])
		_live[id] = b
	return _live[id]


func ids() -> Array:
	return _spots.keys()


## Holds of boats close to a point, for deliveries.
func near(p: Vector3, reach: float) -> Array[Inventory]:
	var out: Array[Inventory] = []
	for b in _live.values():
		if b.global_position.distance_to(p) < reach:
			out.append(b.cargo)
	return out


func age(hours: float) -> void:
	for b in _live.values():
		b.cargo.age(hours)


func to_dict() -> Dictionary:
	var out := _saved.duplicate(true)
	for id in _live:
		if _live[id].moved or not _live[id].cargo.stacks.is_empty():
			out[id] = _live[id].to_dict()
	return out


func from_dict(d: Dictionary) -> void:
	for id: String in d:
		if _spots.has(id):
			_saved[id] = d[id]
			if _live.has(id):
				_live[id].from_dict(d[id])
