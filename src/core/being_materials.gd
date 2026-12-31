class_name BeingMaterials
extends RefCounted
## Materials for people and creatures, looked up by the names used in tools/blender/people.py and beings.py.

const FUR := Vector4(1, 0, 0, 0)
const HIDE := Vector4(0, 1, 0, 0)
const WEAVE := Vector4(0, 0, 1, 0)
const GRAIN := Vector4(0, 0, 0, 1)
const DEFS := {
	being_fur = {channel = FUR, detail_scale = 1.7, detail_amount = 0.75, bump = 0.012, rough = 0.92, sheen = 0.25},
	being_hide = {channel = HIDE, detail_scale = 1.5, detail_amount = 0.55, bump = 0.014, rough = 0.62},
	being_slick = {channel = HIDE, detail_scale = 2.2, detail_amount = 0.45, bump = 0.008, rough = 0.28},
	being_bark = {channel = FUR, detail_scale = 0.9, detail_amount = 0.95, bump = 0.03, rough = 0.95},
	being_shell = {channel = GRAIN, detail_scale = 1.4, detail_amount = 0.4, bump = 0.004, rough = 0.38},
	being_feather = {channel = FUR, detail_scale = 5.0, detail_amount = 0.5, bump = 0.003, rough = 0.55, sheen = 0.3},
	being_horn = {channel = GRAIN, detail_scale = 3.0, detail_amount = 0.5, bump = 0.003, rough = 0.5},
	being_eye = {channel = GRAIN, detail_amount = 0.0, bump = 0.0, rough = 0.08},
	being_glow = {channel = GRAIN, detail_amount = 0.0, bump = 0.0, rough = 0.3, glow = Color(1.0, 0.42, 0.08) * 2.2},
	being_lure = {channel = GRAIN, detail_amount = 0.0, bump = 0.0, rough = 0.3, glow = Color(0.12, 0.62, 1.0) * 1.8},
	being_kraken_eye = {channel = GRAIN, detail_amount = 0.0, bump = 0.0, rough = 0.04, glow = Color(0.55, 0.30, 0.03) * 0.5},
	being_stone = {channel = HIDE, detail_scale = 0.35, detail_amount = 0.8, bump = 0.08, rough = 0.95},
	# Giants are drawn several times larger than they are modelled, so their detail repeats more often and shows from further away.
	giant_fur = {channel = FUR, detail_scale = 6.0, detail_amount = 0.8, bump = 0.05, bump_range = 260.0, rough = 0.95, sheen = 0.2},
	giant_hide = {channel = HIDE, detail_scale = 4.2, detail_amount = 0.75, bump = 0.09, bump_range = 260.0, rough = 0.85},
	giant_slick = {channel = HIDE, detail_scale = 5.0, detail_amount = 0.6, bump = 0.05, bump_range = 260.0, rough = 0.34},
	giant_bark = {channel = FUR, detail_scale = 3.4, detail_amount = 0.9, bump = 0.12, bump_range = 260.0, rough = 0.95},
	giant_stone = {channel = HIDE, detail_scale = 1.8, detail_amount = 0.85, bump = 0.2, bump_range = 260.0, rough = 0.95},
	giant_horn = {channel = GRAIN, detail_scale = 5.0, detail_amount = 0.5, bump = 0.03, bump_range = 200.0, rough = 0.55},
	giant_ice = {channel = GRAIN, detail_scale = 5.0, detail_amount = 0.25, bump = 0.01, bump_range = 200.0, rough = 0.12, sheen = 0.5},
	giant_moon = {channel = GRAIN, detail_amount = 0.0, bump = 0.0, rough = 0.3, glow = Color(0.55, 0.8, 1.0) * 5.0},
	giant_ember = {channel = GRAIN, detail_amount = 0.0, bump = 0.0, rough = 0.3, glow = Color(1.0, 0.32, 0.05) * 4.0},
	p_skin = {channel = GRAIN, detail_scale = 7.0, detail_amount = 0.1, bump = 0.0006, rough = 0.62, tint_slot = 3, sheen = 0.12},
	p_cloth_a = {channel = WEAVE, detail_scale = 3.2, detail_amount = 0.45, bump = 0.002, rough = 0.95, tint_slot = 1, sheen = 0.15},
	p_cloth_b = {channel = WEAVE, detail_scale = 2.8, detail_amount = 0.5, bump = 0.002, rough = 0.95, tint_slot = 2, sheen = 0.15},
	p_leather = {channel = GRAIN, detail_scale = 3.5, detail_amount = 0.5, bump = 0.002, rough = 0.6},
	p_metal = {channel = GRAIN, detail_scale = 5.0, detail_amount = 0.3, bump = 0.0008, rough = 0.42, metal = 0.85},
	p_hair = {channel = FUR, detail_scale = 5.0, detail_amount = 0.8, bump = 0.004, rough = 0.6, tint_slot = 4, sheen = 0.3},
	p_hard = {channel = GRAIN, detail_scale = 4.0, detail_amount = 0.4, bump = 0.001, rough = 0.8},
	p_eye = {channel = GRAIN, detail_amount = 0.0, bump = 0.0, rough = 0.12, wet_amount = 0.0},
}


static func has(name: String) -> bool:
	return DEFS.has(name) or name.ends_with("card")


static func make(name: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	if name.ends_with("card"):
		m.shader = load("res://shaders/being_card.gdshader")
		m.set_shader_parameter("card_tex", load("res://assets/textures/being_card.png"))
		m.set_shader_parameter("tint_slot", 4 if name.begins_with("p_") else 0)
		return m
	m.shader = load("res://shaders/being.gdshader")
	m.set_shader_parameter("detail_tex", load("res://assets/textures/being_detail.png"))
	var d: Dictionary = DEFS[name]
	for k: String in d:
		m.set_shader_parameter(k, d[k])
	return m
