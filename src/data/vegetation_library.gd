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
	birch_a = {h = 17.0, w = 10.0, trunk = 0.24}, birch_b = {h = 13.0, w = 9.0, trunk = 0.24}, maple_a = {h = 17.5, w = 15.0, trunk = 0.4}, beech_a = {h = 22.0, w = 17.0, trunk = 0.52}, willow_a = {h = 11.5, w = 14.0, trunk = 0.62},
	pine_snow_a = {h = 17.0, w = 9.0, trunk = 0.33}, pine_snow_b = {h = 11.0, w = 7.0, trunk = 0.24}, thorn_a = {h = 11.0, w = 11.0, trunk = 0.45}, scrub_a = {h = 6.2, w = 8.0, trunk = 0.3}, ancient_c = {h = 35.0, w = 32.0, trunk = 1.6},
	sapling_a = {h = 5.6, w = 4.0, trunk = 0.0}, sapling_pine = {h = 3.4, w = 2.4, trunk = 0.0},
	kapok_a = {h = 38.0, w = 28.0, trunk = 1.7}, jungle_a = {h = 21.0, w = 17.0, trunk = 0.45}, palm_a = {h = 14.0, w = 10.0, trunk = 0.26},
}
## solid: gets collision; range: draw distance; align: tilts with the ground; sink: metres pushed into the ground;
## group: grows in clusters of this size; radius: spread of a cluster; water: floats on still water
const PROPS := {
	bush_a = {range = 130.0, scale = Vector2(0.7, 1.5)}, bush_b = {range = 130.0, scale = Vector2(0.7, 1.6)}, bush_dead = {range = 120.0, scale = Vector2(0.7, 1.4)},
	fern_a = {range = 70.0, scale = Vector2(0.6, 1.3)}, reed_a = {range = 110.0, scale = Vector2(0.6, 1.2)}, mushroom_a = {range = 60.0, scale = Vector2(0.6, 1.5)},
	rock_a = {range = 260.0, scale = Vector2(0.4, 1.7), solid = true, align = true, sink = 0.25}, rock_b = {range = 260.0, scale = Vector2(0.4, 1.9), solid = true, align = true, sink = 0.3},
	rock_c = {range = 130.0, scale = Vector2(0.25, 0.8), align = true, sink = 0.1}, crag_a = {range = 900.0, scale = Vector2(0.6, 1.7), solid = true, sink = 1.6}, monolith = {range = 700.0, scale = Vector2(0.9, 2.0), solid = true, sink = 0.6},
	bush_berry = {range = 120.0, scale = Vector2(0.7, 1.3), group = 3, radius = 4.0}, bush_scrub = {range = 120.0, scale = Vector2(0.6, 1.4), group = 4, radius = 7.0}, bush_thorn = {range = 120.0, scale = Vector2(0.7, 1.6), group = 5, radius = 5.0}, bush_rust = {range = 130.0, scale = Vector2(0.7, 1.5), group = 3, radius = 6.0},
	fern_b = {range = 90.0, scale = Vector2(0.6, 1.2), group = 5, radius = 4.0}, ivy_a = {range = 60.0, scale = Vector2(0.7, 1.6), group = 4, radius = 3.0, align = true}, toxic_a = {range = 70.0, scale = Vector2(0.6, 1.3), group = 6, radius = 3.0},
	lily_a = {range = 120.0, scale = Vector2(0.7, 1.6), group = 5, radius = 5.0, water = true}, succulent_a = {range = 70.0, scale = Vector2(0.6, 1.5), group = 3, radius = 4.0},
	mushroom_b = {range = 55.0, scale = Vector2(0.7, 1.5), group = 3, radius = 2.5}, mushroom_red = {range = 55.0, scale = Vector2(0.7, 1.4), group = 3, radius = 3.0}, mushroom_giant = {range = 160.0, scale = Vector2(0.6, 1.5), group = 3, radius = 5.0, solid = true}, mushroom_glow = {range = 80.0, scale = Vector2(0.7, 1.6), group = 4, radius = 3.0},
	tracks_paw = {range = 45.0, scale = Vector2(0.8, 1.2), align = true, sink = -0.045}, tracks_hoof = {range = 45.0, scale = Vector2(0.8, 1.1), align = true, sink = -0.045}, tracks_claw = {range = 55.0, scale = Vector2(0.9, 1.5), align = true, sink = -0.05},
	stump_b = {range = 130.0, scale = Vector2(0.7, 1.3), solid = true}, stump_shelf = {range = 110.0, scale = Vector2(0.7, 1.2), solid = true}, fallen_tree = {range = 220.0, scale = Vector2(0.7, 1.15), solid = true, align = true, sink = 0.15}, log_b = {range = 150.0, scale = Vector2(0.7, 1.2), solid = true, align = true},
	branches_a = {range = 60.0, scale = Vector2(0.7, 1.3), align = true}, branches_b = {range = 60.0, scale = Vector2(0.7, 1.3), align = true}, roots_a = {range = 90.0, scale = Vector2(0.7, 1.5), align = true}, pebbles_a = {range = 60.0, scale = Vector2(0.6, 1.5), align = true, group = 2, radius = 4.0},
	boulder_a = {range = 380.0, scale = Vector2(0.5, 1.6), solid = true, align = true, sink = 0.4}, slabs_a = {range = 420.0, scale = Vector2(0.6, 1.5), solid = true, sink = 0.3}, crag_b = {range = 900.0, scale = Vector2(0.7, 1.7), solid = true, sink = 1.0},
	hoodoo_a = {range = 900.0, scale = Vector2(0.6, 1.8), solid = true, sink = 0.4, group = 3, radius = 14.0}, arch_rock = {range = 1000.0, scale = Vector2(0.8, 1.8), solid = true, mesh_shape = true, sink = 0.6}, ice_a = {range = 260.0, scale = Vector2(0.6, 1.9), solid = true, group = 3, radius = 6.0}, rock_snow_a = {range = 260.0, scale = Vector2(0.5, 1.8), solid = true, align = true, sink = 0.25},
	driftwood_a = {range = 110.0, scale = Vector2(0.6, 1.4), align = true}, shells_a = {range = 40.0, scale = Vector2(0.8, 1.4), align = true}, bones_a = {range = 70.0, scale = Vector2(0.8, 1.5), align = true},
	bigleaf_a = {range = 120.0, scale = Vector2(0.7, 1.7), group = 4, radius = 5.0}, treefern_a = {range = 190.0, scale = Vector2(0.7, 1.4), group = 3, radius = 7.0},
	log_a = {range = 180.0, scale = Vector2(0.7, 1.2), solid = true, align = true}, stump_a = {range = 130.0, scale = Vector2(0.7, 1.3), solid = true},
}
const TREE_IDS: Array[StringName] = [&"pine_a", &"pine_b", &"pine_c", &"oak_a", &"oak_b", &"ancient_a", &"ancient_b", &"dark_a", &"dead_a", &"dead_b", &"swamp_a",
	&"birch_a", &"birch_b", &"maple_a", &"beech_a", &"willow_a", &"pine_snow_a", &"pine_snow_b", &"thorn_a", &"scrub_a", &"ancient_c", &"sapling_a", &"sapling_pine", &"kapok_a", &"jungle_a", &"palm_a"]

static var _meshes: Dictionary[StringName, Mesh] = {}
static var _shapes: Dictionary[StringName, Shape3D] = {}


## Mesh of a model with game materials applied. Main thread only.
static func mesh(id: StringName) -> Mesh:
	if not _meshes.has(id):
		var file := "res://assets/models/nature/%s.glb" % id
		var scene: Node = (load(file if ResourceLoader.exists(file) else "res://assets/models/%s.glb" % id) as PackedScene).instantiate()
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
			_shapes[id] = mesh(id).create_trimesh_shape() if PROPS[id].get("mesh_shape", false) else mesh(id).create_convex_shape(true, true)
	return _shapes[id]
