class_name PoiStreamer
extends Node3D
## Builds points of interest when the player gets near and reports first visits.

signal discovered(poi: Dictionary)

const LOAD_RANGE := 750.0
const FIND_RANGE := 42.0

var data: WorldData
var found: Dictionary[String, bool] = {}
var _live: Dictionary[String, Node3D] = {}
var _focus := Vector2.ZERO
var _timer := 0.0


func setup(world: WorldData) -> void:
	data = world


func set_focus(p: Vector3) -> void:
	_focus = Vector2(p.x, p.z)


func _process(delta: float) -> void:
	_timer -= delta
	if data == null or _timer > 0.0:
		return
	_timer = 0.4
	refresh()


func refresh() -> void:
	for p in data.pois:
		var d := _focus.distance_to(Vector2(p.x, p.z))
		if d < LOAD_RANGE and not _live.has(p.id):
			_live[p.id] = _build(p)
			add_child(_live[p.id])
		elif d > LOAD_RANGE + 120.0 and _live.has(p.id):
			_live[p.id].queue_free()
			_live.erase(p.id)
		if d < (60.0 if p.type == "settlement" else FIND_RANGE) and not found.has(p.id):
			found[p.id] = true
			discovered.emit(p)


func _build(p: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = p.id
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([data.world_seed, p.id])
	match p.type:
		"settlement":
			SettlementBuilder.new(data, root).build()
		"stone_circle":
			var n := rng.randi_range(7, 10)
			for i in n:
				if rng.randf() < 0.14:
					continue
				var a: float = p.rot + i * TAU / n
				var tilt := Basis(Vector3(cos(a), 0, sin(a)), rng.randf_range(-0.16, 0.16))
				spawn(root, data, &"monolith", p.x + cos(a) * 9.0, p.z + sin(a) * 9.0, -a, rng.randf_range(1.0, 1.7), 0.5, tilt)
			spawn(root, data, &"rock_b", p.x, p.z, p.rot, 1.4, 0.7)
		"shipwreck":
			spawn(root, data, &"shipwreck", p.x, p.z, p.rot, 1.0, 1.1, Basis(Vector3(cos(p.rot), 0, -sin(p.rot)), 0.12))
		_:
			spawn(root, data, StringName(p.type), p.x, p.z, p.rot, 1.0, 0.15)
	return root


## Instances a model on the ground with trimesh collision.
static func spawn(parent: Node3D, world: WorldData, id: StringName, x: float, z: float, yaw: float, size := 1.0, sink := 0.0, tilt := Basis.IDENTITY) -> Node3D:
	var node: Node3D = (load("res://assets/models/%s.glb" % id) as PackedScene).instantiate()
	MaterialLibrary.apply(node)
	node.transform = Transform3D(tilt * Basis(Vector3.UP, yaw).scaled(Vector3.ONE * size), Vector3(x, world.height_at(x, z) - sink, z))
	for mi: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		mi.visibility_range_end = 1400.0
		var body := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		cs.shape = _trimesh(mi.mesh)
		body.add_child(cs)
		mi.add_child(body)
	parent.add_child(node)
	return node


static var _shapes: Dictionary[Mesh, Shape3D] = {}

static func _trimesh(m: Mesh) -> Shape3D:
	if not _shapes.has(m):
		_shapes[m] = m.create_trimesh_shape()
	return _shapes[m]
