class_name ShopLayout
extends RefCounted
## Floor plan of the shop in its own coordinates (x right, z towards the road). Matches tools/blender/shop_models.py.
## Knows the rooms and doorways of each size of shop, and finds walking paths around the furniture.

const F := 0.35                    ## Floor height above the ground.
const DOOR := Vector3(0, F, 3.85)
const CELL := 0.25
const BODY := 0.28
const DEEP := 4.4                  ## Size of a room that is built on.
const WIDE := 5.0
## The kitchen in the back room, when it is there and not in a cookhouse: centre x, z, size x, z, height.
const BACK_KITCHEN := {hearth = [-4.57, -3.5, 1.16, 2.45, 3.0], prep = [-1.9, -3.4, 2.3, 0.95, 0.9], barrel = [-2.6, -5.15, 0.66, 0.66, 0.88]}

var tier := 0                      ## 0 hut, 1 timber-framed house, 2 the same with an upper floor.
var annexes: Array[String] = []    ## north, west
var pieces: Array[Dictionary] = []
var fixed: Array[Rect2] = []       ## Solid things that cannot be moved.
var queue: Array[Vector3] = []
var area := Rect2()
var _grid := AStarGrid2D.new()
var _door_cell := Vector2i.ZERO


func _init(size_of_shop := 0, with_rooms: Array[String] = []) -> void:
	tier = size_of_shop
	annexes = with_rooms


func with_kitchen(on: bool) -> void:
	fixed.clear()
	if on:
		for s: Array in BACK_KITCHEN.values():
			fixed.append(Rect2(s[0] - s[2] * 0.5, s[1] - s[3] * 0.5, s[2], s[3]))


## Where a room is joined to the building: origin on the middle of its open side, +z leads into it.
static func annex_place(name_id: String, size_of_shop: int) -> Transform3D:
	if name_id == "west":
		return Transform3D(Basis(Vector3.UP, -PI / 2), Vector3(-5.25, 0, 1.25))
	return Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0, -2.0) if size_of_shop == 0 else Vector3(1.95, 0, -5.65))


## Name -> floor between the walls.
func rooms_of(level: int) -> Dictionary:
	if level == 1:
		return {upper = Rect2(-5.14, -5.54, 10.28, 9.28)} if tier == 2 else {}
	var out := {shop = Rect2(-2.42, -1.93, 4.84, 5.71)} if tier == 0 else {shop = Rect2(-5.14, -1.33, 10.28, 5.07), back = Rect2(-5.14, -5.54, 6.97, 4.07), side = Rect2(1.97, -5.54, 3.17, 4.07)}
	if "west" in annexes and tier > 0:
		out.west = Rect2(-9.56, -1.16, 4.2, 4.82)
	if "north" in annexes:
		out.north = Rect2(-2.41, -6.31, 4.82, 4.24) if tier == 0 else Rect2(-0.46, -9.96, 4.82, 4.2)
	return out


## Doorways with the ground on both sides that has to stay clear.
func ways_of(level: int) -> Array[Rect2]:
	if level == 1:
		return [Rect2(4.1, -4.6, 1.2, 1.2)]
	var out: Array[Rect2] = [Rect2(-0.38, 3.2, 0.76, 1.3)]
	if tier > 0:
		out.append_array([Rect2(0.47, -1.98, 0.8, 1.15), Rect2(1.4, -2.85, 1.05, 0.7)] as Array[Rect2])
		if "west" in annexes:
			out.append(Rect2(-5.95, 0.87, 1.4, 0.76))
	if "north" in annexes:
		out.append(Rect2(0.47, -2.65, 0.76, 1.3) if tier == 0 else Rect2(0.47, -6.35, 0.76, 1.4))
	return out


func build() -> void:
	var walk: Array[Rect2] = []
	for r: Rect2 in rooms_of(0).values():
		walk.append(r.grow(-BODY))
	walk.append_array(ways_of(0))
	walk.append(Rect2(-0.9, 4.0, 1.9, 2.2) if tier == 0 else Rect2(-1.3, 4.0, 2.6, 3.0))
	if tier > 0:
		walk.append(Rect2(-2.6, 4.1, 7.4, 1.2))
	var hard: Array[Rect2] = []
	for r in fixed:
		hard.append(r.grow(BODY))
	for p in pieces:
		if int(p.floor) == 0 and not Furnishing.kinds()[p.kind].has("flat"):
			hard.append(Furnishing.rect(p).grow(BODY))
	area = walk[0]
	for r in walk:
		area = area.merge(r)
	area = Rect2((area.position / CELL).floor() * CELL, (area.size / CELL).ceil() * CELL + Vector2.ONE * CELL)
	_grid.region = Rect2i(0, 0, roundi(area.size.x / CELL), roundi(area.size.y / CELL))
	_grid.cell_size = Vector2.ONE * CELL
	_grid.offset = area.position + Vector2.ONE * CELL * 0.5
	_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_grid.update()
	for y in _grid.region.size.y:
		for x in _grid.region.size.x:
			var p := _grid.get_point_position(Vector2i(x, y))
			var ok := walk.any(func(r: Rect2) -> bool: return r.has_point(p)) and not hard.any(func(r: Rect2) -> bool: return r.has_point(p))
			_grid.set_point_solid(Vector2i(x, y), not ok)
	_door_cell = _cell(DOOR + Vector3(0, 0, -0.4))
	_line_up()


## The queue runs from the counter back along the way to the door and leaves the door itself free.
func _line_up() -> void:
	queue.clear()
	for p in pieces:
		if p.kind.begins_with("counter"):
			var at := stand_of(p)
			queue.append(at)
			var way := _grid.get_point_path(_cell(at), _door_cell)
			var gone := 0.0
			for i in range(1, way.size()):
				gone += way[i].distance_to(way[i - 1])
				if gone >= 0.75 and queue.size() < 6 and way[i].distance_to(Vector2(DOOR.x, DOOR.z)) > 1.1:
					gone = 0.0
					queue.append(Vector3(way[i].x, F, way[i].y))
	if queue.is_empty():
		queue.append(DOOR + Vector3(0, 0, -1.0))
	while queue.size() < 5:   # A small room: they stand wherever there is space.
		var best := Vector3.INF
		for y in _grid.region.size.y:
			for x in _grid.region.size.x:
				var g := _grid.get_point_position(Vector2i(x, y))
				var p := Vector3(g.x, F, g.y)
				if not _grid.is_point_solid(Vector2i(x, y)) and g.y > queue[0].z - 0.6 and g.y < 3.4 and g.distance_to(Vector2(DOOR.x, DOOR.z)) > 0.95 and p.distance_to(queue[0]) < best.distance_to(queue[0]) and queue.all(func(q: Vector3) -> bool: return q.distance_to(p) > 0.62) and reaches(p):
					best = p
		if best == Vector3.INF:
			break
		queue.append(best)


## Where somebody stands to use a piece: in front of it, or on another free side of a table.
func stand_of(p: Dictionary) -> Vector3:
	var s := Furnishing.size_of(p.kind)
	var f := Furnishing.front(p)
	var c := Vector2(p.x, p.z)
	var tries: Array[Vector2] = [c + f * (s.z * 0.5 + 0.48)]
	if p.kind == "table":
		tries.append(c - f * (s.z * 0.5 + 0.48))
		for side: float in [-1.0, 1.0]:
			tries.append(c + f.orthogonal() * side * (s.x * 0.5 + 0.48))
	for t in tries:
		var v := Vector3(t.x, F, t.y)
		if reaches(v):
			return v
	return Vector3(tries[0].x, F, tries[0].y)


func behind(p: Dictionary) -> Vector3:
	var t := Vector2(p.x, p.z) - Furnishing.front(p) * (Furnishing.size_of(p.kind).z * 0.5 + 0.42)
	return Vector3(t.x, F, t.y)


## Whether one can walk from the door to within a step of p.
func reaches(p: Vector3) -> bool:
	if _grid.region.size == Vector2i.ZERO:
		return false
	var c := _cell(p)
	return _grid.get_point_position(c).distance_to(Vector2(p.x, p.z)) < 0.45 and not _grid.is_point_solid(c) and (c == _door_cell or not _grid.get_id_path(_door_cell, c).is_empty())


func _cell(p: Vector3) -> Vector2i:
	var c := Vector2i(floori((p.x - area.position.x) / CELL), floori((p.z - area.position.y) / CELL))
	c = c.clamp(Vector2i.ZERO, _grid.region.size - Vector2i.ONE)
	if not _grid.is_point_solid(c):
		return c
	for r in range(1, 8):
		var best := Vector2i(-1, -1)
		var bd := INF
		for y in range(-r, r + 1):
			for x in range(-r, r + 1):
				var q := c + Vector2i(x, y)
				if _grid.is_in_boundsv(q) and not _grid.is_point_solid(q):
					var d := _grid.get_point_position(q).distance_to(Vector2(p.x, p.z))
					if d < bd:
						bd = d
						best = q
		if best.x >= 0:
			return best
	return c


func is_free(p: Vector3) -> bool:
	if not area.has_point(Vector2(p.x, p.z)):
		return true
	return not _grid.is_point_solid(_grid_cell(p))


func _grid_cell(p: Vector3) -> Vector2i:
	return Vector2i(floori((p.x - area.position.x) / CELL), floori((p.z - area.position.y) / CELL)).clamp(Vector2i.ZERO, _grid.region.size - Vector2i.ONE)


## Points to walk through, in shop coordinates. Straightened, so people do not zigzag along the grid.
func path(from: Vector3, to: Vector3) -> Array[Vector3]:
	var raw := _grid.get_point_path(_cell(from), _cell(to))
	var out: Array[Vector3] = []
	var i := 0
	while i < raw.size() - 1:
		var j := raw.size() - 1
		while j > i + 1 and not _clear(raw[i], raw[j]):
			j -= 1
		out.append(Vector3(raw[j].x, F, raw[j].y))
		i = j
	return out


func _clear(a: Vector2, b: Vector2) -> bool:
	var n := ceili(a.distance_to(b) / 0.1)
	for i in n + 1:
		var p := a.lerp(b, float(i) / n)
		if not is_free(Vector3(p.x, 0, p.y)):
			return false
	return true


func _in_annex(p: Vector3, margin: float) -> bool:
	for k in annexes:
		if rooms_of(0).has(k) and rooms_of(0)[k].grow(margin).has_point(Vector2(p.x, p.z)):
			return true
	return false


## Height of the walking surface above the ground, in shop coordinates.
func floor_at(p: Vector3) -> float:
	if _in_annex(p, 0.25):
		return F
	if tier == 0:
		return 0.0 if absf(p.x) > (2.5 if p.z < 3.9 else 1.15) or p.z < -2.1 else F * smoothstep(5.65, 4.75, p.z)
	return 0.0 if absf(p.x) > 5.5 or p.z < -6.0 else F * smoothstep(6.75, 5.85, p.z)


func is_inside(p: Vector3) -> bool:
	if p.y > -0.5 and p.y < 2.9 and _in_annex(p, 0.2):
		return true
	if tier == 0:
		return absf(p.x) < 2.5 and p.z > -2.0 and p.z < 3.9 and p.y > -0.5 and p.y < 3.4
	return absf(p.x) < 5.3 and p.z > -5.7 and p.z < 3.9 and p.y > -0.5 and p.y < (3.6 if tier == 1 else 6.4)
