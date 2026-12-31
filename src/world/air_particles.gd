class_name AirParticles
extends Node3D
## Small things drifting around the camera that give each region its own air: leaves, pollen, spores, fireflies, ash, blown snow, sea spray.

## kind: size (m), amount, life, fall (m/s), drift (share of the wind), wander (turbulence), color, glow, spin (card flutters), box (m), when: day, night or always.
const KINDS := {
	leaves = {size = 0.085, amount = 70, life = 9.0, fall = 0.75, drift = 2.2, wander = 0.9, color = Color(0.42, 0.24, 0.08), spin = true, box = Vector3(16, 6, 16)},
	green_leaves = {size = 0.07, amount = 45, life = 9.0, fall = 0.7, drift = 2.0, wander = 0.9, color = Color(0.24, 0.28, 0.09), spin = true, box = Vector3(16, 6, 16)},
	pollen = {size = 0.016, amount = 130, life = 7.0, fall = 0.03, drift = 0.8, wander = 0.35, color = Color(0.95, 0.90, 0.70, 0.55), box = Vector3(10, 3, 10), when = "day"},
	fireflies = {size = 0.03, amount = 46, life = 6.0, fall = -0.02, drift = 0.1, wander = 0.8, color = Color(0.75, 1.0, 0.28), glow = 3.2, box = Vector3(16, 2.0, 16), when = "night"},
	spores = {size = 0.022, amount = 150, life = 9.0, fall = -0.05, drift = 0.25, wander = 0.4, color = Color(0.45, 0.85, 0.78, 0.8), glow = 0.7, box = Vector3(11, 3.5, 11)},
	swamp_gas = {size = 0.02, amount = 110, life = 6.0, fall = -0.18, drift = 0.3, wander = 0.35, color = Color(0.62, 0.66, 0.35, 0.6), box = Vector3(12, 2, 12)},
	dust = {size = 0.028, amount = 190, life = 4.0, fall = 0.05, drift = 5.5, wander = 0.7, color = Color(0.66, 0.52, 0.38, 0.45), box = Vector3(14, 3, 14)},
	drift_snow = {size = 0.03, amount = 260, life = 3.2, fall = 0.35, drift = 7.0, wander = 0.8, color = Color(0.95, 0.97, 1.0, 0.75), box = Vector3(14, 3, 14)},
	spray = {size = 0.02, amount = 120, life = 3.0, fall = 0.4, drift = 4.0, wander = 0.5, color = Color(0.86, 0.92, 0.95, 0.4), box = Vector3(13, 2.5, 13)},
	embers = {size = 0.03, amount = 220, life = 8.0, fall = 0.55, drift = 1.2, wander = 0.9, color = Color(1.0, 0.36, 0.08), glow = 4.0, box = Vector3(18, 7, 18)},
	moths = {size = 0.05, amount = 26, life = 7.0, fall = -0.02, drift = 0.1, wander = 1.6, color = Color(0.16, 0.42, 0.62), spin = true, box = Vector3(12, 2.5, 12), when = "day"},
	seeds = {size = 0.03, amount = 120, life = 9.0, fall = 0.02, drift = 2.6, wander = 0.7, color = Color(0.95, 0.93, 0.84, 0.7), box = Vector3(16, 4, 16), when = "day"},
	glints = {size = 0.018, amount = 150, life = 5.0, fall = 0.12, drift = 0.6, wander = 0.5, color = Color(0.85, 0.94, 1.0), glow = 1.6, box = Vector3(12, 4, 12)},
}
## Regions with an air of their own.
const BY_REGION := {jungle = ["spores", "moths", "fireflies", "green_leaves"], plains = ["seeds", "pollen", "fireflies"], peaks = ["drift_snow", "glints"]}
const BY_BIOME := {
	WorldData.Biome.GRASSLAND: ["pollen", "fireflies"], WorldData.Biome.TEMPERATE: ["leaves", "fireflies"], WorldData.Biome.ANCIENT: ["spores", "green_leaves"], WorldData.Biome.DARK: ["spores", "leaves"],
	WorldData.Biome.SWAMP: ["swamp_gas", "fireflies"], WorldData.Biome.WASTELAND: ["dust"], WorldData.Biome.FROZEN: ["drift_snow"], WorldData.Biome.MOUNTAIN: ["dust"], WorldData.Biome.COAST: ["spray"],
}

var _emitters: Dictionary[String, GPUParticles3D] = {}


func update(camera_pos: Vector3, biome: int, env: EnvironmentController) -> void:
	global_position = camera_pos + Vector3(0, 1.0, 0)
	var land: Array = BY_REGION.get(Session.place.get("kind", ""), []) if biome != WorldData.Biome.COAST else []
	var wanted: Array = (land if not land.is_empty() else BY_BIOME.get(biome, [])) if not env.sheltered and env.state.rain < 0.3 else []
	for k: String in wanted:
		if not _emitters.has(k):
			_emitters[k] = _make(k)
	if env.omen == &"embers" and not env.sheltered:
		wanted = ["embers"]
		if not _emitters.has("embers"):
			_emitters["embers"] = _make("embers")
	var night := env.is_night()
	for k: String in _emitters:
		var d: Dictionary = KINDS[k]
		var when: String = d.get("when", "always")
		var p := _emitters[k]
		p.emitting = k in wanted and (when == "always" or (when == "night") == night)
		(p.process_material as ParticleProcessMaterial).gravity = Vector3(0.8, 0, 0.6) * env.state.wind * d.drift * 0.5
		p.amount_ratio = 1.0 if d.drift < 3.0 else clampf(env.state.wind * 1.2 - 0.15, 0.05, 1.0)


func _make(k: String) -> GPUParticles3D:
	var d: Dictionary = KINDS[k]
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = d.box
	pm.direction = Vector3.DOWN if d.fall > 0.0 else Vector3.UP
	pm.spread = 40.0
	pm.initial_velocity_min = absf(d.fall) * 0.6
	pm.initial_velocity_max = absf(d.fall) * 1.4
	pm.gravity = Vector3.ZERO
	pm.turbulence_enabled = true
	pm.turbulence_noise_strength = d.wander
	pm.turbulence_noise_scale = 2.2
	pm.scale_min = 0.6
	pm.scale_max = 1.4
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.2, 0.75, 1.0])
	fade.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 1), Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	var ramp := GradientTexture1D.new()
	ramp.gradient = fade
	pm.color_ramp = ramp
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	m.albedo_color = d.color
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * d.size
	if d.get("spin", false):
		pm.particle_flag_rotate_y = true
		pm.angle_min = -180.0
		pm.angle_max = 180.0
		pm.angular_velocity_min = -160.0
		pm.angular_velocity_max = 160.0
		m.billboard_mode = BaseMaterial3D.BILLBOARD_DISABLED
		quad.size = Vector2(d.size, d.size * 0.7)
		quad.orientation = PlaneMesh.FACE_Y
	else:
		m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		m.albedo_texture = Effects.soft_dot()
	if d.has("glow"):
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = Color(d.color.r * d.glow, d.color.g * d.glow, d.color.b * d.glow, d.color.a)
	quad.material = m
	var p := GPUParticles3D.new()
	p.process_material = pm
	p.draw_pass_1 = quad
	p.amount = d.amount
	p.lifetime = d.life
	p.preprocess = d.life * 0.7
	p.visibility_aabb = AABB(Vector3(-30, -20, -30), Vector3(60, 40, 60))
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)
	return p
