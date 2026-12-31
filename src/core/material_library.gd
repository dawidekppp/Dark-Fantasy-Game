class_name MaterialLibrary
extends RefCounted
## Maps the material names used in the Blender exports to shared Godot materials.

const TEX := "res://assets/textures/"
## Building, prop and nature materials: tex = texture set, color = tint, rough, metal, glow = emission strength, cull = both sides.
const WORLD_MATERIALS := {
	mushroom_pale = {color = Color(0.66, 0.60, 0.50), rough = 0.6}, mushroom_red = {color = Color(0.36, 0.07, 0.05), rough = 0.42}, mushroom_giant = {color = Color(0.40, 0.30, 0.24), rough = 0.6}, mushroom_shelf = {color = Color(0.52, 0.36, 0.2)},
	mushroom_glow = {color = Color(0.28, 0.42, 0.42), glow = 0.55, glow_color = Color(0.25, 0.75, 0.72), rough = 0.5}, succulent = {color = Color(0.36, 0.42, 0.33), rough = 0.6}, mud_clod = {color = Color(0.30, 0.225, 0.155)},
	ice_block = {color = Color(0.56, 0.70, 0.80), rough = 0.12, glow = 0.05, glow_color = Color(0.4, 0.7, 0.9)}, driftwood = {tex = "planks", color = Color(1.35, 1.3, 1.22)}, bone = {tex = "bone"}, rope = {color = Color(0.36, 0.29, 0.19)},
	tracks_paw = {card = "paw"}, tracks_hoof = {card = "hoof"}, tracks_claw = {card = "claw"},
	thatch = {tex = "thatch"}, slate = {tex = "slate", rough = 0.7}, logs = {tex = "logs"}, cobble = {tex = "cobble"}, limewash = {tex = "limewash"}, limewash_in = {tex = "limewash", color = Color(0.92, 0.88, 0.8)}, ancientstone = {tex = "ancientstone"}, ancient_dark = {tex = "ancientstone", color = Color(0.55, 0.55, 0.58)},
	plaster_ochre = {tex = "limewash", color = Color(0.86, 0.68, 0.46)}, plaster_grey = {tex = "limewash", color = Color(0.68, 0.70, 0.70)}, plaster_red = {tex = "limewash", color = Color(0.72, 0.48, 0.38)},
	floorboards = {tex = "planks", color = Color(0.82, 0.74, 0.66)}, wood_pale = {tex = "planks", color = Color(1.5, 1.38, 1.2)}, wood_red = {tex = "planks", color = Color(0.85, 0.42, 0.32)}, wood_blue = {tex = "planks", color = Color(0.5, 0.66, 0.74)}, wood_green = {tex = "planks", color = Color(0.55, 0.68, 0.5)},
	soot = {tex = "masonry", color = Color(0.32, 0.30, 0.29)}, rust = {tex = "rust", rough = 0.7, metal = 0.35}, steel = {tex = "rust", color = Color(1.1, 1.1, 1.15), rough = 0.42, metal = 0.75}, copper = {color = Color(0.48, 0.25, 0.14), metal = 0.85, rough = 0.4}, gold = {color = Color(0.72, 0.52, 0.2), metal = 0.95, rough = 0.32},
	fur = {tex = "fur"}, rug = {tex = "rug", cull = true}, canvas = {tex = "cloth", color = Color(0.62, 0.55, 0.42), cull = true}, canvas_red = {tex = "cloth", color = Color(0.42, 0.13, 0.10), cull = true}, canvas_green = {tex = "cloth", color = Color(0.22, 0.29, 0.18), cull = true}, canvas_blue = {tex = "cloth", color = Color(0.17, 0.23, 0.32), cull = true}, canvas_white = {tex = "cloth", color = Color(0.72, 0.69, 0.60), cull = true}, sack = {tex = "cloth", color = Color(0.46, 0.38, 0.26)},
	clay = {color = Color(0.36, 0.20, 0.13), rough = 0.75}, clay_dark = {color = Color(0.16, 0.13, 0.11), rough = 0.6}, wax = {color = Color(0.68, 0.60, 0.44), rough = 0.5}, paper = {color = Color(0.60, 0.53, 0.40)}, straw = {tex = "thatch", color = Color(1.15, 1.05, 0.8)}, meat = {color = Color(0.36, 0.10, 0.08), rough = 0.5}, fish = {color = Color(0.40, 0.44, 0.46), rough = 0.3, metal = 0.2}, bread = {color = Color(0.50, 0.30, 0.13)}, cheese = {color = Color(0.66, 0.48, 0.18), rough = 0.6}, pumpkin = {color = Color(0.55, 0.24, 0.06), rough = 0.6}, turnip = {color = Color(0.58, 0.46, 0.50)}, apple = {color = Color(0.42, 0.09, 0.05), rough = 0.35},
	water_pool = {color = Color(0.015, 0.05, 0.055), rough = 0.05, cull = true},
	broth = {color = Color(0.20, 0.13, 0.06), rough = 0.15}, cabbage = {color = Color(0.32, 0.42, 0.24), rough = 0.6},
	bottle_green = {color = Color(0.07, 0.17, 0.10), rough = 0.08}, bottle_red = {color = Color(0.26, 0.04, 0.05), rough = 0.08}, bottle_blue = {color = Color(0.06, 0.12, 0.24), rough = 0.08}, bottle_amber = {color = Color(0.30, 0.16, 0.04), rough = 0.08}, coal = {color = Color(0.03, 0.03, 0.03), rough = 0.5}, embers = {color = Color(0.10, 0.04, 0.02), glow = 3.2, glow_color = Color(1.0, 0.32, 0.07)}, lamp_lit = {color = Color(0.6, 0.45, 0.25), glow = 5.0, glow_color = Color(1.0, 0.6, 0.26)}, candle_flame = {color = Color(1, 0.8, 0.4), glow = 5.0, glow_color = Color(1.0, 0.62, 0.25)}, soil = {color = Color(0.15, 0.105, 0.07)}, rune = {color = Color(0.1, 0.2, 0.2), glow = 1.1, glow_color = Color(0.25, 0.8, 0.75)},
}
static var _cache: Dictionary[String, Material] = {}


## `tree_height` > 0 returns the tree variant: canopy-shaped normals, sway and near-distance culling (impostors take over).
static func get_material(name: String, tree_height := 0.0) -> Material:
	name = name.get_slice(".", 0)
	var key := "%s|%.1f" % [name, tree_height]
	if not _cache.has(key):
		_cache[key] = _make(name, tree_height)
	return _cache[key]


static func _tex(file: String) -> Texture2D:
	return load(TEX + file + ".png")


static func _make(name: String, tree_height: float) -> Material:
	if BeingMaterials.has(name):
		return BeingMaterials.make(name)
	if name.begins_with("sea_"):   # sea_fish, sea_jelly, sea_<colour>_<sway %>, see tools/blender/sea_floor.py
		var m := ShaderMaterial.new()
		var part := name.split("_")
		m.shader = load("res://shaders/%s.gdshader" % (part[1] if part.size() == 2 else "sea_plant"))
		if part.size() > 2:
			m.set_shader_parameter("tint", Color.html(part[1]))
			m.set_shader_parameter("sway", float(part[2]) / 100.0)
			m.set_shader_parameter("noise_tex", _tex("noise_rgb"))
		return m
	if name.begins_with("leaf_"):
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/foliage.gdshader")
		m.set_shader_parameter("albedo_tex", _tex("card_" + name.trim_prefix("leaf_")))
		m.set_shader_parameter("tree_height", tree_height)
		return m
	if name.begins_with("bark_"):
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/bark.gdshader")
		m.set_shader_parameter("albedo_tex", _tex(name + "_albedo"))
		m.set_shader_parameter("normal_tex", _tex(name + "_normal"))
		m.set_shader_parameter("tree_height", tree_height)
		return m
	if name.begins_with("rock"):
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/rock.gdshader")
		m.set_shader_parameter("ground_albedo", load(TEX + "ground_albedo.png"))
		m.set_shader_parameter("ground_normal", load(TEX + "ground_normal.png"))
		if name == "rock_red":
			m.set_shader_parameter("tint", Color(1.0, 0.80, 0.62))
			m.set_shader_parameter("layer", 11.0)
			m.set_shader_parameter("cover_layer", 6.0)
		elif name == "rock_turf":   # Burial mounds: earth below, grass on top.
			m.set_shader_parameter("layer", 1.0)
			m.set_shader_parameter("cover_layer", 0.0)
		elif name == "rock_cave":   # The inside of a cavern: no light from the sky, no snow or moss on the floor.
			m.set_shader_parameter("sky", 0.1)
		elif name == "rock_snow":
			m.set_shader_parameter("always_snow", 1.0)
		return m
	if WORLD_MATERIALS.has(name):
		return _world_material(WORLD_MATERIALS[name])
	if name.begins_with("c_") or name.begins_with("glow_"):
		return _plain(name)
	var s := StandardMaterial3D.new()
	s.roughness = 0.9
	s.vertex_color_use_as_albedo = true   # White on models without vertex colours.
	match name:
		"planks", "planks_dark", "plaster", "masonry", "shingle", "leather":
			var t := name.trim_suffix("_dark")
			s.albedo_texture = _tex(t + "_albedo")
			s.normal_enabled = true
			s.normal_texture = _tex(t + "_normal")
			if name == "planks_dark":
				s.albedo_color = Color(0.55, 0.5, 0.47)
			if name == "leather":
				s.roughness = 0.65
		"cloth", "cloth_cloak", "cloth_tunic", "cloth_dark", "cloth_red":
			s.albedo_texture = _tex("cloth_albedo")
			s.normal_enabled = true
			s.normal_texture = _tex("cloth_normal")
			s.cull_mode = BaseMaterial3D.CULL_DISABLED
			s.albedo_color = {cloth = Color(0.42, 0.38, 0.30), cloth_cloak = Color(0.20, 0.215, 0.19), cloth_tunic = Color(0.27, 0.22, 0.16), cloth_dark = Color(0.13, 0.12, 0.115), cloth_red = Color(0.30, 0.085, 0.07)}[name]
			s.roughness = 0.95
		"shop_glass":
			s.albedo_color = Color(0.55, 0.58, 0.5, 0.22)
			s.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			s.roughness = 0.12
			s.cull_mode = BaseMaterial3D.CULL_DISABLED
		"iron":
			s.albedo_color = Color(0.16, 0.16, 0.17)
			s.metallic = 0.8
			s.roughness = 0.55
		"brass":
			s.albedo_color = Color(0.55, 0.4, 0.18)
			s.metallic = 0.9
			s.roughness = 0.45
		"skin":
			s.albedo_color = Color(0.52, 0.37, 0.28)
			s.roughness = 0.7
		"eye":
			s.albedo_color = Color(0.05, 0.05, 0.06)
			s.roughness = 0.2
		"glass":
			# Old bubbly panes: light passes both ways and the lit room behind glows at night.
			s.albedo_color = Color(0.20, 0.22, 0.19, 0.42)
			s.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			s.roughness = 0.12
			s.metallic_specular = 0.7
			s.emission_enabled = true
			s.emission = Color(1.0, 0.55, 0.22)
			s.emission_energy_multiplier = 0.0
		"window", "lamp_glow", "lantern_glow":
			# Emission strength follows the night through the owner of these materials (see EnvironmentController).
			s.albedo_color = Color(0.14, 0.11, 0.07) if name == "window" else Color(0.6, 0.45, 0.25)
			s.emission_enabled = true
			s.emission = Color(1.0, 0.55, 0.2)
			s.emission_energy_multiplier = 0.0
			s.roughness = 0.3
		"water_dark":
			s.albedo_color = Color(0.02, 0.03, 0.03)
			s.roughness = 0.08
		"mushroom_cap":
			s.albedo_color = Color(0.34, 0.16, 0.10)
			s.roughness = 0.6
		"mushroom_stem":
			s.albedo_color = Color(0.62, 0.56, 0.45)
		"charcoal":
			s.albedo_color = Color(0.05, 0.045, 0.04)
		_:
			push_warning("No material mapping for '%s'" % name)
			s.albedo_color = Color.MAGENTA
	return s


## Untextured materials of items and kitchenware. c_<hex>_<roughness %>[_m for metal], glow_<name> for things that shine.
static func _plain(name: String) -> StandardMaterial3D:
	const GLOW := {glow_blue = [Color(0.10, 0.22, 0.42), Color(0.18, 0.5, 1.0), 1.4], glow_pale = [Color(0.72, 0.76, 0.86), Color(0.5, 0.6, 0.95), 0.35], glow_ember = [Color(0.5, 0.1, 0.03), Color(1.0, 0.28, 0.05), 2.2],
		glow_frost = [Color(0.62, 0.78, 0.86), Color(0.3, 0.65, 0.95), 0.5], glow_moon = [Color(0.55, 0.66, 0.85), Color(0.45, 0.6, 1.0), 1.5], glow_moss = [Color(0.2, 0.4, 0.1), Color(0.4, 0.9, 0.25), 1.2], glow_flame = [Color(1.0, 0.6, 0.2), Color(1.0, 0.55, 0.16), 5.0]}
	var s := StandardMaterial3D.new()
	s.vertex_color_use_as_albedo = true
	if name.begins_with("glow_"):
		var g: Array = GLOW.get(name, GLOW.glow_pale)
		s.albedo_color = g[0]
		s.emission_enabled = true
		s.emission = g[1]
		s.emission_energy_multiplier = g[2]
		s.roughness = 0.4
		return s
	var part := name.split("_")
	s.albedo_color = Color.html(part[1]).darkened(0.12)
	s.roughness = float(part[2]) / 100.0
	if part.size() > 3:
		s.metallic = 0.85
	return s


static func _world_material(d: Dictionary) -> StandardMaterial3D:
	var s := StandardMaterial3D.new()
	s.roughness = d.get("rough", 0.92)
	s.metallic = d.get("metal", 0.0)
	s.albedo_color = d.get("color", Color.WHITE)
	if d.has("tex"):
		s.albedo_texture = _tex(d.tex + "_albedo")
		s.normal_enabled = true
		s.normal_texture = _tex(d.tex + "_normal")
	if d.has("card"):   # Flat overlay on the ground.
		s.albedo_texture = _tex("card_" + d.card)
		s.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		s.render_priority = 1
	if d.has("glow"):
		s.emission_enabled = true
		s.emission = d.glow_color
		s.emission_energy_multiplier = d.glow
	if d.get("cull", false):
		s.cull_mode = BaseMaterial3D.CULL_DISABLED
	return s


## Applies game materials to every mesh below `root`.
static func apply(root: Node) -> void:
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		for i in mi.mesh.get_surface_count():
			var src := mi.mesh.surface_get_material(i)
			if src:
				mi.set_surface_override_material(i, get_material(src.resource_name))
