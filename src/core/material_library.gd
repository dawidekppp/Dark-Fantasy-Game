class_name MaterialLibrary
extends RefCounted
## Maps the material names used in the Blender exports to shared Godot materials.

const TEX := "res://assets/textures/"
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
	if name == "rock":
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/rock.gdshader")
		m.set_shader_parameter("ground_albedo", load(TEX + "ground_albedo.png"))
		m.set_shader_parameter("ground_normal", load(TEX + "ground_normal.png"))
		return m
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
		glow_frost = [Color(0.62, 0.78, 0.86), Color(0.3, 0.65, 0.95), 0.5], glow_moss = [Color(0.2, 0.4, 0.1), Color(0.4, 0.9, 0.25), 1.2], glow_flame = [Color(1.0, 0.6, 0.2), Color(1.0, 0.55, 0.16), 5.0]}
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


## Applies game materials to every mesh below `root`.
static func apply(root: Node) -> void:
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		for i in mi.mesh.get_surface_count():
			var src := mi.mesh.surface_get_material(i)
			if src:
				mi.set_surface_override_material(i, get_material(src.resource_name))
