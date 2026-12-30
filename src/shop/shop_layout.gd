class_name ShopLayout
extends RefCounted
## Floor plan of the shop in its own coordinates (x right, z towards the square). Matches tools/blender/shop_models.py.
## Also finds walking paths for customers around the furniture.

const F := 0.35                    ## Floor height above the ground.
const DOOR := Vector3(0, F, 3.85)
const CELL := 0.25
const BODY := 0.3
## Solid things: centre x, centre z, size x, size z, height. One floor plan for the first hut, one for the larger houses.
const HUT := {
	counter = [1.35, 0.6, 1.66, 0.6, 1.0], shelf_a = [-2.15, 2.55, 0.48, 2.14, 2.05], shelf_d = [-2.15, 0.3, 0.48, 2.14, 2.05], pantry = [2.13, 2.55, 0.5, 1.55, 2.0],
	rack = [-1.2, -1.6, 2.25, 0.6, 2.1], bed = [1.3, -1.4, 2.05, 1.0, 0.55],
}
const HOUSE := {
	counter = [3.35, 0.3, 2.7, 0.76, 1.0], shelf_a = [-4.9, 2.4, 0.48, 2.14, 2.05], shelf_b = [-4.9, 0.1, 0.48, 2.14, 2.05], shelf_d = [-2.6, -1.09, 2.14, 0.48, 2.05], shelf_c = [4.9, 2.6, 0.48, 2.14, 2.05],
	table = [-1.9, 1.5, 1.7, 1.0, 0.78], bench = [2.7, 3.5, 1.5, 0.32, 0.45], barrel_front = [-0.95, 3.45, 0.6, 0.55, 0.9],
	pantry = [0.75, -5.27, 1.55, 0.5, 2.0], rack = [4.83, -4.3, 0.6, 2.25, 2.1], cold = [4.75, -2.2, 0.68, 1.17, 0.82], bed = [2.55, -4.5, 1.0, 2.05, 0.55],
}
## The kitchen in the back room, when it is there and not in a cookhouse.
const BACK_KITCHEN := {hearth = [-4.57, -3.5, 1.16, 2.45, 3.0], prep = [-1.9, -3.4, 2.3, 0.95, 0.9], barrel = [-2.6, -5.15, 0.66, 0.66, 0.88]}
## [id, title, place, turn, where customers stand]
const HUT_SHELVES := [["shelf_a", "Long shelf", Vector3(-2.15, 0, 2.55), PI / 2, Vector3(-1.4, 0, 2.55)], ["shelf_d", "Back shelf", Vector3(-2.15, 0, 0.3), PI / 2, Vector3(-1.4, 0, 0.3)]]
const HOUSE_SHELVES := [["shelf_a", "Long shelf", Vector3(-4.9, 0, 2.4), PI / 2, Vector3(-4.1, 0, 2.4)], ["shelf_d", "Back shelf", Vector3(-2.6, 0, -1.09), 0.0, Vector3(-2.6, 0, -0.35)], ["table", "Display table", Vector3(-1.9, 0, 1.5), 0.0, Vector3(-1.9, 0, 2.45)],
	["shelf_b", "Side shelf", Vector3(-4.9, 0, 0.1), PI / 2, Vector3(-4.1, 0, 0.1)], ["shelf_c", "Window shelf", Vector3(4.9, 0, 2.6), -PI / 2, Vector3(4.1, 0, 2.6)]]
const HUT_QUEUE: Array[Vector3] = [Vector3(1.3, F, 1.4), Vector3(0.5, F, 1.9), Vector3(-0.2, F, 1.3), Vector3(-0.3, F, 2.2), Vector3(0.3, F, 2.8), Vector3(-0.4, F, 0.6)]
const HOUSE_QUEUE: Array[Vector3] = [Vector3(2.9, F, 1.15), Vector3(2.6, F, 1.95), Vector3(1.7, F, 2.45), Vector3(0.7, F, 2.7), Vector3(0.9, F, 1.7), Vector3(-0.2, F, 1.0)]

var tier := 0                      ## 0 hut, 1 timber-framed house, 2 the same with an upper floor.
var area := Rect2()                ## Where customers walk: sales room and porch.
var queue: Array[Vector3] = []
var _grid := AStarGrid2D.new()


func _init(size_of_shop := 0) -> void:
	tier = size_of_shop
	area = Rect2(-2.5, -2.0, 5.0, 8.0) if tier == 0 else Rect2(-5.25, -1.5, 10.5, 8.5)
	queue = HUT_QUEUE if tier == 0 else HOUSE_QUEUE


func solids() -> Dictionary:
	return HUT if tier == 0 else HOUSE


func shelves() -> Array:
	return HUT_SHELVES if tier == 0 else HOUSE_SHELVES


func build(with: Array[String]) -> void:
	_grid.region = Rect2i(0, 0, int(area.size.x / CELL), int(area.size.y / CELL))
	_grid.cell_size = Vector2.ONE * CELL
	_grid.offset = area.position + Vector2.ONE * CELL * 0.5
	_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_grid.update()
	for y in _grid.region.size.y:
		for x in _grid.region.size.x:
			var p := _grid.get_point_position(Vector2i(x, y))
			var bad := (absf(p.x) > 5.14 - BODY or p.y < -1.33 + BODY) if tier > 0 else (absf(p.x) > 2.42 - BODY or p.y < -1.9 + BODY)
			if absf(p.y - 3.85) < 0.11 + BODY and absf(p.x) > 0.6 - BODY:
				bad = true
			if tier > 0 and absf(p.y - 5.7) < 0.35 and absf(p.x) > 1.6:   # Porch rail.
				bad = true
			for k in with:
				var s: Array = solids()[k]
				if absf(p.x - s[0]) < s[2] * 0.5 + BODY and absf(p.y - s[1]) < s[3] * 0.5 + BODY:
					bad = true
			if bad:
				_grid.set_point_solid(Vector2i(x, y))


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
					var d := Vector2(x, y).length()
					if d < bd:
						bd = d
						best = q
		if best.x >= 0:
			return best
	return c


func is_free(p: Vector3) -> bool:
	if not area.has_point(Vector2(p.x, p.z)):
		return true
	return not _grid.is_point_solid(Vector2i(floori((p.x - area.position.x) / CELL), floori((p.z - area.position.y) / CELL)))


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


## Height of the walking surface above the ground, in shop coordinates.
func floor_at(p: Vector3) -> float:
	if tier == 0:
		return 0.0 if absf(p.x) > (2.5 if p.z < 3.9 else 1.15) or p.z < -2.1 else F * smoothstep(5.65, 4.75, p.z)
	return 0.0 if absf(p.x) > 5.5 or p.z < -6.0 else F * smoothstep(6.75, 5.85, p.z)


func is_inside(p: Vector3) -> bool:
	if tier == 0:
		return absf(p.x) < 2.5 and p.z > -2.0 and p.z < 3.9 and p.y > -0.5 and p.y < 3.4
	return absf(p.x) < 5.3 and p.z > -5.7 and p.z < 3.9 and p.y > -0.5 and p.y < (3.6 if tier == 1 else 6.4)
