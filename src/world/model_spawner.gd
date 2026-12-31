class_name ModelSpawner
extends RefCounted
## Turns exported models into scene nodes: materials, collision, draw distance. Knows nothing about where things belong.

const FOLDERS: Array[String] = ["places/", "town/", "nature/", "works/", "sea/", ""]
const INTERIOR_LAYER := 1 << 9        ## Furniture. The sun and moon skip it when casting shadows (roofs shade it anyway).
## Small or flat things the player should not bump into.
const SOFT: Array[StringName] = [&"candle_lit", &"candelabra", &"chandelier", &"herbs_hang", &"pot_hang", &"mugs", &"books", &"rug_a", &"lantern_hang", &"lantern_wall", &"flowerbox", &"ingots", &"pitchfork",
	&"bones_human", &"arms_ground", &"crop_cabbage", &"crop_pumpkin", &"cooking_spit", &"basket_a", &"bucket_a", &"paving", &"war_banner", &"crop_grain", &"crop_flax", &"crop_carrot", &"crop_turnip",
	&"kelp_a", &"kelp_b", &"seagrass", &"coral_fan", &"coral_horn", &"sponge", &"anemone", &"starfish", &"anchor"]
## Furniture and goods that get a cheap convex shape. Everything else collides with its real triangles.
const CONVEX: Array[StringName] = [&"table_a", &"table_round", &"chair_a", &"stool_a", &"bench_a", &"bed", &"shelf_a", &"bookshelf", &"shelf_jars", &"cupboard", &"wardrobe", &"chest_a", &"bar_counter", &"keg_rack", &"altar", &"pew", &"loom",
	&"crate_a", &"crate_b", &"barrel_a", &"sack_a", &"planter", &"woodpile", &"hay_bale", &"rack_store", &"anvil", &"quench", &"bellows", &"grindstone", &"weapon_rack", &"workbench", &"coal_pile", &"sawhorse", &"lumber", &"chopping",
	&"wheel_a", &"trough", &"handcart", &"alchemy_table", &"still", &"cauldron_a", &"fence_wattle", &"fence_rail", &"fence_broken", &"wall_stone", &"wall_broken", &"palisade", &"beehive", &"hayrick", &"grave_a", &"grave_b", &"tomb", &"net_rack", &"fish_rack", &"stake_wall", &"goods_rack", &"works_board", &"athanor", &"hidebeam"]

static var _paths: Dictionary[StringName, String] = {}
static var _shapes: Dictionary[Mesh, Shape3D] = {}
static var _dead: Dictionary[String, Material] = {}


static func path_of(id: StringName) -> String:
	if not _paths.has(id):
		_paths[id] = ""
		for f in FOLDERS:
			var p := "res://assets/models/%s%s.glb" % [f, id]
			if ResourceLoader.exists(p):
				_paths[id] = p
				break
		if _paths[id].is_empty():
			push_error("No model called '%s'" % id)
	return _paths[id]


## `reach` is the draw distance. `lived_in` false gives dark windows. `indoors` marks furniture.
static func spawn(parent: Node3D, id: StringName, xform: Transform3D, reach := 1400.0, lived_in := true, indoors := false) -> Node3D:
	var path := path_of(id)
	if path.is_empty():
		return Node3D.new()
	var node: Node3D = (load(path) as PackedScene).instantiate()
	node.name = String(id)
	node.transform = xform
	_dress(node, id, lived_in)
	for mi: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		mi.visibility_range_end = reach
		if indoors:
			mi.layers = INTERIOR_LAYER
		if not id in SOFT:
			var body := StaticBody3D.new()
			var cs := CollisionShape3D.new()
			cs.shape = shape_of(mi.mesh, id in CONVEX)
			body.add_child(cs)
			mi.add_child(body)
	parent.add_child(node)
	return node


## Many copies of one model in as few draw calls as possible (fences, crops, palisade). `xforms` are relative to `parent`.
static func spawn_many(parent: Node3D, id: StringName, xforms: Array[Transform3D], reach := 220.0) -> void:
	if xforms.is_empty() or path_of(id).is_empty():
		return
	var src: Node3D = (load(path_of(id)) as PackedScene).instantiate()
	_dress(src, id, true)
	for mi: MeshInstance3D in src.find_children("*", "MeshInstance3D", true, false):
		var mesh: Mesh = mi.mesh.duplicate()
		for i in mesh.get_surface_count():
			mesh.surface_set_material(i, mi.get_surface_override_material(i))
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mesh
		mm.instance_count = xforms.size()
		for i in xforms.size():
			mm.set_instance_transform(i, xforms[i])
		var out := MultiMeshInstance3D.new()
		out.multimesh = mm
		out.visibility_range_end = reach
		parent.add_child(out)
		if not id in SOFT:
			var body := StaticBody3D.new()
			var shape := shape_of(mi.mesh, id in CONVEX)
			for t in xforms:
				var o := body.create_shape_owner(body)
				body.shape_owner_set_transform(o, t)
				body.shape_owner_add_shape(o, shape)
			parent.add_child(body)
	src.free()


static func shape_of(m: Mesh, convex: bool) -> Shape3D:
	if not _shapes.has(m):
		_shapes[m] = m.create_convex_shape(true, true) if convex else m.create_trimesh_shape()
	return _shapes[m]


static func _dress(node: Node3D, id: StringName, lived_in: bool) -> void:
	var tree: float = VegetationLibrary.TREES[id].h if VegetationLibrary.TREES.has(id) else 0.0
	for mi: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		for i in mi.mesh.get_surface_count():
			var src := mi.mesh.surface_get_material(i)
			if src == null:
				continue
			var m := MaterialLibrary.get_material(src.resource_name, tree)
			if not lived_in and src.resource_name.begins_with("glass"):
				m = _unlit(src.resource_name, m)
			mi.set_surface_override_material(i, m)


## Copy of a glowing material that stays dark at night.
static func _unlit(key: String, m: Material) -> Material:
	if not _dead.has(key):
		var c: StandardMaterial3D = m.duplicate()
		c.emission_enabled = false
		_dead[key] = c
	return _dead[key]
