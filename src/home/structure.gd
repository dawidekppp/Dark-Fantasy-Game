class_name Structure
extends Node3D
## One thing the player has put on their land: first a marked-out site with a growing timber frame, then the real
## building with furniture, doors, lights and everything needed to work in it.

const STROKE := 1.15               ## Seconds the player holds the key for one step of the work.

static var _boxes: Dictionary[String, AABB] = {}

var id := 0
var kind := ""
var def := {}
var done := 0.0                    ## Share of the building work, 1 = finished.
var level := 1                     ## 1 to 3. Workplaces keep theirs in Workplace.
var game: Gameplay
var _body: Node3D
var _builder: PlaceBuilder
var _frame: Array[Node3D] = []


static func create(g: Gameplay, what: String, n: int, at: Vector3, yaw: float, progress := 0.0) -> Structure:
	var s := Structure.new()
	s.game = g
	s.kind = what
	s.def = Property.catalogue()[what]
	s.id = n
	s.done = progress
	s.position = at
	s.rotation.y = yaw
	s.name = "%s_%d" % [what, n]
	return s


## Outline on the ground in the building's own space: x, z, width, depth.
static func outline(what: String) -> Rect2:
	var d: Dictionary = Property.catalogue()[what]
	if d.has("size"):
		return Rect2(d.size[0], d.size[1], d.size[2], d.size[3])
	if d.has("trunk"):
		return Rect2(-d.trunk * 0.5, -d.trunk * 0.5, d.trunk, d.trunk)
	var b := box_of(d.model)
	return Rect2(b.position.x, b.position.z, b.size.x, b.size.z)


static func box_of(model: String) -> AABB:
	if not _boxes.has(model):
		var n: Node3D = (load(path_of(model)) as PackedScene).instantiate()
		var box := AABB()
		for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
			box = mi.mesh.get_aabb() if box.size == Vector3.ZERO else box.merge(mi.mesh.get_aabb())
		n.free()
		_boxes[model] = box
	return _boxes[model]


static func path_of(model: String) -> String:
	var own := "res://assets/models/shop/%s.glb" % model
	return own if model in ["cookhouse", "building", "building_tall"] else ModelSpawner.path_of(StringName(model))


func is_finished() -> bool:
	return done >= 1.0


const STORE: Array[float] = [1.0, 1.6, 2.3]
const LEVELS := 3
const NEEDS := {2: {plank = 8, nails = 2}, 3: {plank = 18, nails = 6}}


## Storehouses, homes and trade buildings can be improved here. Workplaces do it on their own page.
func can_grow() -> bool:
	return is_finished() and (def.has("storage") or def.has("beds") or def.has("effect"))


func shown_level() -> int:
	return game.production.works[def.works].level if def.has("works") else level


## What the building gives at a level.
func gives(key: String, at := 0) -> float:
	var n := at if at > 0 else level
	var v := float(def.get(key, 0.0))
	match key:
		"storage": return v * STORE[n - 1]
		"beds": return v + (n - 1) if v > 0.0 else 0.0
		"charm": return v + (n - 1) * 1.5 if can_grow() else v
	return v


func grow_cost() -> int:
	return int(float(def.coins) * (0.8 if level == 1 else 1.9))


func grow_problem() -> String:
	if level >= LEVELS:
		return "Fully built"
	var need := mini(int(def.rank) + level - 1, ShopBook.RANKS.size() - 1)
	if game.book.rank() < need:
		return "Needs %s" % ShopBook.RANKS[need].to_lower()
	for k: String in NEEDS[level + 1]:
		if game.property.count(StringName(k)) < int(NEEDS[level + 1][k]):
			return "Needs %d x %s" % [int(NEEDS[level + 1][k]), Items.of(StringName(k)).title.to_lower()]
	return "" if game.book.money >= grow_cost() else "Needs %d coins" % grow_cost()


func grow() -> bool:
	if not can_grow() or grow_problem() != "":
		return false
	game.book.spend(grow_cost())
	for k: String in NEEDS[level + 1]:
		game.property.take(StringName(k), int(NEEDS[level + 1][k]))
	level += 1
	_put_up()
	game.shop.apply_upgrades()
	game.property.changed.emit()
	game.sound(&"hammer", _middle())
	return true


## What one more level brings, in words.
func grow_text() -> String:
	var out := PackedStringArray()
	if def.has("storage"):
		out.append("storage from %d to %d litres" % [gives("storage"), gives("storage", level + 1)])
	if def.has("beds"):
		out.append("beds from %d to %d" % [gives("beds"), gives("beds", level + 1)])
	match def.get("effect", ""):
		"stable": out.append("90 more litres on every wagon and faster horses")
		"maps": out.append("one more hidden place on every map")
	out.append("a prettier property")
	var t := ", ".join(out)
	return t.left(1).to_upper() + t.substr(1)


## Every level leaves something to see around the walls.
func _show_level() -> void:
	var n := shown_level()
	if n < 2 or def.has("small") or kind == "field":
		return
	var r := outline_here()
	_builder.put(&"lamp_post", r.end.x + 0.5, r.end.y + 0.4, 0.0)
	_builder.put(&"barrel_a", r.position.x - 0.6, r.position.y + r.size.y * 0.35, 0.4)
	_builder.put(&"crate_a", r.position.x - 0.7, r.position.y + r.size.y * 0.35 + 1.0, 0.2)
	if n >= 3:
		_builder.put(&"lamp_post", r.position.x - 0.5, r.end.y + 0.4, 0.0)
		_builder.put(&"planter", r.end.x + 0.6, r.position.y + r.size.y * 0.5, PI * 0.5)
		_builder.put(&"bench_a", r.end.x + 0.6, r.position.y + r.size.y * 0.5 - 1.9, PI * 0.5)


func outline_here() -> Rect2:
	return outline(kind)


func _ready() -> void:
	_put_up()


func _exit_tree() -> void:
	if not def.has("shop"):
		Footprints.drop(_middle())


func _middle() -> Vector3:
	var r := outline_here().get_center()
	return global_transform * Vector3(r.x, 0, r.y)


## Builds what can be seen for the present state.
func _put_up() -> void:
	if _body:
		_body.queue_free()
	_frame.clear()
	_builder = null
	_body = Node3D.new()
	_body.top_level = true         # PlaceBuilder works in world coordinates.
	add_child(_body)
	_body.global_transform = Transform3D.IDENTITY
	if not def.has("small") and not def.has("shop"):
		var r := outline_here()
		Footprints.add(global_transform, AABB(Vector3(r.position.x, 0, r.position.y), Vector3(r.size.x, 1, r.size.y)), 0.0 if def.has("size") else 0.35)
	if is_finished():
		_furnish()
	else:
		_site()


## Does a little every frame, like the places in the world.
func work(until: int) -> bool:
	if _builder == null:
		return false
	_builder.work(until)
	if _builder.is_done():
		_builder = null
	return true


# ---------------------------------------------------------------- the finished building

func _furnish() -> void:
	if def.has("shop") or def.has("room"):
		return
	_builder = PlaceBuilder.new(game.world.data, _body, position.x, position.z, rotation.y, hash([kind, id]))
	if kind == "cookhouse":
		var n: Node3D = (load(path_of(def.model)) as PackedScene).instantiate()
		MaterialLibrary.apply(n)
		add_child(n)
		n.reparent(_body)
		for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
			var body := StaticBody3D.new()
			var cs := CollisionShape3D.new()
			cs.shape = mi.mesh.create_trimesh_shape()
			body.add_child(cs)
			mi.add_child(body)
	elif def.model != "":
		_builder.put_now(StringName(def.model), 0, 0, 0.0, {size = def.get("scale", 1.0), sink = 0.12 if def.has("trunk") else 0.0})
	if def.has("works"):
		_workplace(WorksData.works()[def.works])
	if kind == "field":
		var rails := []
		for i in 5:
			for side: float in [-1.0, 1.0]:
				rails.append([side * 5.3, -6.3 + i * 3.1 - 0.05, PI * 0.5])
		for i in 3:
			rails.append([-3.1 + i * 3.1, -7.3, 0.0])
		_builder.many(&"fence_rail", rails, 260.0)
		_builder.put(&"scarecrow", 0.0, -2.7, 0.3)
	if def.has("storage"):
		var at := storage_door()
		_builder.put(&"goods_rack", at.x + 1.7, at.y, 0.0, {reach = 90.0})
		var h := Hotspot.make(_body, Vector3(1.7, 1.3, 1.0), Vector3.ZERO, func() -> String: return "Open the storeroom   %d / %d l" % [ceili(game.shop.storage.bulk()), game.shop.storage.max_bulk], func() -> void: game.ui.open_transfer(game.shop.storage))
		h.global_transform = Transform3D(Basis(Vector3.UP, rotation.y), _ground(Vector2(at.x + 1.7, at.y)) + Vector3(0, 0.65, 0))
	_show_level()
	if kind == "depot":
		_builder.put(&"crate_a", 1.9, 0.4, 0.3)
		_builder.put(&"barrel_a", 1.8, -0.7, 0.0)


## In front of the door, beside the way in.
func storage_door() -> Vector2:
	var e: Array = SettlementBuilder.ENTRANCES.get(def.model, [0.0, outline_here().end.y])
	return Vector2(e[0] + (0.0 if def.model != "warehouse" else 0.8), e[1] + 0.9)


## Supplies crate, goods rack, notice board, beds and the main tool of a place where something is made.
func _workplace(d: Dictionary) -> void:
	for part: Array in [["input", &"crate_b"], ["output", &"goods_rack"], ["board", &"works_board"]]:
		if d.has(part[0]) and not d[part[0]].is_empty():
			_at(part[1], d[part[0]])
	for b: Array in d.get("beds", []):
		_at(&"bed_soil", b)
	match kind:
		"sawmill": _at(&"sawbench", [0.6, 0.1, -0.1, 0.0])
		"tannery": _at(&"hidebeam", [-2.0, 0.06, 0.75, 0.0])
		"alchemy": _at(&"athanor", [-2.3, 0.34, 0.5, PI * 0.5])


func _at(model: StringName, at: Array) -> void:
	var opt := {reach = 90.0}
	if at[1] > 0.0 and kind != "field":
		opt.y = position.y + at[1]
	_builder.put(model, at[0], at[2], at[3], opt)


func _ground(p: Vector2) -> Vector3:
	var v := global_transform * Vector3(p.x, 0, p.y)
	return Vector3(v.x, game.world.data.height_at(v.x, v.z), v.z)


# ---------------------------------------------------------------- the building site

func _site() -> void:
	var r := outline_here().grow(0.0 if def.has("small") else -0.35)
	var high := float(def.high) if def.has("high") else 0.0 if def.has("size") else box_of(def.model).end.y * float(def.get("scale", 1.0))
	var big := r.get_area() > 8.0
	for c: Vector2 in [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]:   # Stakes with a line between them.
		_beam(_ground(c) - Vector3(0, 0.3, 0), _ground(c) + Vector3(0, 0.75, 0), 0.07)
	var ring: Array[Vector2] = [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y), r.position]
	for i in 4:
		_beam(_ground(ring[i]) + Vector3(0, 0.6, 0), _ground(ring[i + 1]) + Vector3(0, 0.6, 0), 0.018, "rope")
	if big and not def.has("shop") and not def.has("room"):
		_builder = PlaceBuilder.new(game.world.data, _body, position.x, position.z, rotation.y, id)
		_builder.put(&"lumber", r.position.x + 1.6, r.end.y + 1.1, PI * 0.5 + 0.1)
		_builder.put(&"sawhorse", r.end.x - 1.4, r.end.y + 1.3, 0.2)
	if big and high > 0.0:
		_timber_frame(r, minf(high, 9.0))
	_show_progress()
	var size := Vector3(r.size.x + 0.9, 2.2, r.size.y + 0.9)
	var h := Hotspot.make(_body, size, Vector3(0, 1.1, 0), _site_prompt, hammer.bind(1.0))
	h.global_transform = Transform3D(Basis(Vector3.UP, rotation.y), _middle())
	h.hold = STROKE
	h.repeat = true
	h.tool = "hammer"


func _site_prompt() -> String:
	return "Build the %s   %d%%" % [String(def.title).to_lower(), int(done * 100.0)]


## Posts, plates, braces and rafters. They appear one after the other as the work goes on.
func _timber_frame(r: Rect2, high: float) -> void:
	var eave := clampf(high * 0.48, 2.2, 5.2)
	var base := _middle().y
	var at := func(x: float, y: float, z: float) -> Vector3:
		var v := global_transform * Vector3(x, 0, z)
		return Vector3(v.x, base + y, v.z)
	var nx := maxi(ceili(r.size.x / 2.6), 1)
	var nz := maxi(ceili(r.size.y / 2.6), 1)
	var x := func(i: int) -> float: return r.position.x + r.size.x * i / nx
	var z := func(i: int) -> float: return r.position.y + r.size.y * i / nz
	var parts: Array[Array] = []
	for zz: float in [r.position.y, r.end.y]:
		parts.append([at.call(r.position.x, 0.1, zz), at.call(r.end.x, 0.1, zz), 0.2])
	for xx: float in [r.position.x, r.end.x]:
		parts.append([at.call(xx, 0.1, r.position.y), at.call(xx, 0.1, r.end.y), 0.2])
	for i in nx + 1:
		for zz: float in [r.position.y, r.end.y]:
			parts.append([at.call(x.call(i), 0.0, zz), at.call(x.call(i), eave, zz), 0.17])
	for i in range(1, nz):
		for xx: float in [r.position.x, r.end.x]:
			parts.append([at.call(xx, 0.0, z.call(i)), at.call(xx, eave, z.call(i)), 0.17])
	for zz: float in [r.position.y, r.end.y]:
		parts.append([at.call(r.position.x, eave, zz), at.call(r.end.x, eave, zz), 0.18])
	for i in nx + 1:
		parts.append([at.call(x.call(i), eave, r.position.y), at.call(x.call(i), eave, r.end.y), 0.15])
	for i in nx:
		for zz: float in [r.position.y, r.end.y]:
			parts.append([at.call(x.call(i), 0.2, zz), at.call(x.call(i) + r.size.x / nx * 0.9, eave - 0.1, zz), 0.1])
	var mid := r.get_center().y
	parts.append([at.call(r.position.x, high * 0.95, mid), at.call(r.end.x, high * 0.95, mid), 0.17])
	for i in nx * 2 + 1:
		for zz: float in [r.position.y, r.end.y]:
			var xx := r.position.x + r.size.x * i / (nx * 2)
			parts.append([at.call(xx, eave, zz), at.call(xx, high * 0.95, mid), 0.11])
	for k in 5:   # Roof laths.
		for s: float in [-1.0, 1.0]:
			var t := (k + 0.5) / 5.0
			var zz := lerpf(r.position.y if s < 0 else r.end.y, mid, t)
			parts.append([at.call(r.position.x, lerpf(eave, high * 0.95, t) + 0.08, zz), at.call(r.end.x, lerpf(eave, high * 0.95, t) + 0.08, zz), 0.07])
	for p in parts:
		var b := _beam(p[0], p[1], p[2])
		b.visible = false
		_frame.append(b)


func _beam(a: Vector3, b: Vector3, thick: float, material := "planks") -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(thick, a.distance_to(b), thick)
	m.mesh = box
	m.material_override = MaterialLibrary.get_material("c_8a7550_95" if material == "rope" else "planks")
	_body.add_child(m)
	m.global_transform = Transform3D(Basis(Quaternion(Vector3.UP, (b - a).normalized())), (a + b) * 0.5)
	return m


func _show_progress() -> void:
	for i in _frame.size():
		_frame[i].visible = i < done * _frame.size()


## One step of the work. `strokes` may be a part of one for hired builders.
func hammer(strokes: float) -> void:
	if is_finished():
		return
	done = minf(done + strokes / float(def.work), 1.0)
	if done > 0.999:
		done = 1.0
		game.sound(&"place", global_position)
		_put_up()
		game.property.finished(self)
		return
	if strokes >= 1.0:
		game.sound(&"hammer", _middle())
	_show_progress()


func to_dict() -> Dictionary:
	return {id = id, kind = kind, x = position.x, z = position.z, yaw = rotation.y, done = done, level = level}
