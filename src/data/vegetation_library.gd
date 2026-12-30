class_name VegetationLibrary
extends RefCounted
## Placement and rendering facts for every scattered model.
## Trees get an impostor column so far forests cost one quad per tree.

## trunk: collision radius (0 = none), h: height used for impostors, wind: sway strength
const TREES := {
	pine_a = {h = 19.6, w = 9.4, trunk = 0.34}, pine_b = {h = 14.6, w = 8.0, trunk = 0.27}, pine_c = {h = 24.6, w = 10.2, trunk = 0.42},
	oak_a = {h = 16.0, w = 15.0, trunk = 0.42}, oak_b = {h = 13.0, w = 13.0, trunk = 0.36},
	ancient_a = {h = 28.0, w = 30.0, trunk = 1.5}, ancient_b = {h = 34.0, w = 32.0, trunk = 1.25},
	dark_a = {h = 19.0, w = 15.0, trunk = 0.45}, dead_a = {h = 13.0, w = 9.0, trunk = 0.34}, dead_b = {h = 10.5, w = 8.0, trunk = 0.26}, swamp_a = {h = 17.0, w = 13.0, trunk = 0.55},
}
## solid: gets collision; range: draw distance; align: tilts with the ground; sink: metres pushed into the ground
const PROPS := {
	bush_a = {range = 130.0, scale = Vector2(0.7, 1.5)}, bush_b = {range = 130.0, scale = Vector2(0.7, 1.6)}, bush_dead = {range = 120.0, scale = Vector2(0.7, 1.4)},
	fern_a = {range = 70.0, scale = Vector2(0.6, 1.3)}, reed_a = {range = 110.0, scale = Vector2(0.6, 1.2)}, mushroom_a = {range = 60.0, scale = Vector2(0.6, 1.5)},
	rock_a = {range = 260.0, scale = Vector2(0.4, 1.7), solid = true, align = true, sink = 0.25}, rock_b = {range = 260.0, scale = Vector2(0.4, 1.9), solid = true, align = true, sink = 0.3},
	rock_c = {range = 130.0, scale = Vector2(0.25, 0.8), align = true, sink = 0.1}, crag_a = {range = 900.0, scale = Vector2(0.6, 1.7), solid = true, sink = 1.6}, monolith = {range = 700.0, scale = Vector2(0.9, 2.0), solid = true, sink = 0.6},
	log_a = {range = 180.0, scale = Vector2(0.7, 1.2), solid = true, align = true}, stump_a = {range = 130.0, scale = Vector2(0.7, 1.3), solid = true},
}
const TREE_IDS: Array[StringName] = [&"pine_a", &"pine_b", &"pine_c", &"oak_a", &"oak_b", &"ancient_a", &"ancient_b", &"dark_a", &"dead_a", &"dead_b", &"swamp_a"]

static var _meshes: Dictionary[StringName, Mesh] = {}
static var _shapes: Dictionary[StringName, Shape3D] = {}


## Mesh of a model with game materials applied. Main thread only.
static func mesh(id: StringName) -> Mesh:
	if not _meshes.has(id):
		var scene: Node = (load("res://assets/models/%s.glb" % id) as PackedScene).instantiate()
		var mi: MeshInstance3D = scene.find_children("*", "MeshInstance3D", true, false)[0]
		var m: Mesh = mi.mesh.duplicate()
		var wind_h: float = TREES[id].h if TREES.has(id) else 1.0
		for s in m.get_surface_count():
			m.surface_set_material(s, MaterialLibrary.get_material(mi.mesh.surface_get_material(s).resource_name, wind_h if TREES.has(id) else 0.0))
		scene.free()
		_meshes[id] = m
	return _meshes[id]


static func shape(id: StringName) -> Shape3D:
	if not _shapes.has(id):
		if TREES.has(id):
			var c := CylinderShape3D.new()
			c.radius = TREES[id].trunk
			c.height = 8.0
			_shapes[id] = c
		else:
			_shapes[id] = mesh(id).create_convex_shape(true, true)
	return _shapes[id]
