class_name UnderwaterView
extends Node3D
## Everything that changes on screen when the camera goes under: colour and haze of the water, shafts of light, drifting
## specks, and the daylight that fades with depth. Works in the sea, in lakes and in rivers. Child of World.

var world: World
var ink := 0.0                      ## 1 in the middle of the kraken's cloud. Set by Kraken, fades by itself.
var under := false
var _quad := MeshInstance3D.new()
var _mat := ShaderMaterial.new()
var _specks := GPUParticles3D.new()
var _bubbles := GPUParticles3D.new()
var _was := false


func setup(w: World) -> void:
	world = w
	var q := QuadMesh.new()
	q.size = Vector2(2, 2)
	_mat.shader = load("res://shaders/underwater.gdshader")
	_mat.set_shader_parameter("noise_tex", load("res://assets/textures/noise_rgb.png"))
	_mat.render_priority = 120
	_quad.mesh = q
	_quad.material_override = _mat
	_quad.extra_cull_margin = 16000.0
	_quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_quad.visible = false
	add_child(_quad)
	_make(_specks, 420, 9.0, 0.013, Vector3(13, 9, 13), Color(0.62, 0.78, 0.74, 0.55), Vector3(0.03, -0.05, 0.02))
	_make(_bubbles, 34, 3.2, 0.028, Vector3(0.12, 0.1, 0.12), Color(0.8, 0.95, 1.0, 0.7), Vector3(0, 1.4, 0))


func _make(p: GPUParticles3D, amount: int, life: float, size: float, box: Vector3, tint: Color, drift: Vector3) -> void:
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	m.emission_box_extents = box
	m.gravity = Vector3.ZERO
	m.direction = drift.normalized()
	m.spread = 35.0
	m.initial_velocity_min = drift.length() * 0.5
	m.initial_velocity_max = drift.length() * 1.4
	m.scale_min = 0.4
	m.scale_max = 1.6
	p.process_material = m
	var q := QuadMesh.new()
	q.size = Vector2.ONE * size * 2.0
	var s := StandardMaterial3D.new()
	s.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	s.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	s.albedo_texture = Effects.soft_dot()
	s.albedo_color = tint
	s.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	q.material = s
	p.draw_pass_1 = q
	p.amount = amount
	p.lifetime = life
	p.preprocess = life
	p.local_coords = false
	p.emitting = false
	p.visibility_aabb = AABB(-box - Vector3.ONE * 4.0, box * 2.0 + Vector3.ONE * 8.0)
	add_child(p)


## Height of the waves above the still sea at a point. The same three waves as in water.gdshader.
func wave_at(x: float, z: float) -> float:
	var d := -world.data.height_at(x, z)
	if d < 1.0 or world.data.water_level_at(x, z, -d) != WorldData.SEA_LEVEL:
		return 0.0
	var a: float = smoothstep(1.0, 14.0, d) * smoothstep(1500.0, 500.0, Vector2(x - world.player.global_position.x, z - world.player.global_position.z).length()) * (0.45 + world.env.state.storm * 1.9)
	var t := world.env._wind_time
	var q := Vector2(x, z)
	for i in 2:   # The drawn points also move sideways, so look for the one that has come to stand here.
		var f1 := TAU / 38.0 * (0.8 * q.x + 0.6 * q.y - 5.5 * t)
		var f2 := TAU / 23.0 * (0.34 * q.x + 0.94 * q.y - 4.4 * t)
		var f3 := TAU / 11.0 * (-0.5 * q.x + 0.866 * q.y - 3.2 * t)
		if i == 1:
			return a * (0.42 * sin(f1) + 0.26 * sin(f2) + 0.12 * sin(f3))
		q -= a * (Vector2(0.8, 0.6) * 0.42 * cos(f1) + Vector2(0.34, 0.94) * 0.26 * cos(f2) + Vector2(-0.5, 0.866) * 0.12 * cos(f3))
	return 0.0


## Called by World every frame with the camera position. Returns whether the camera is in the water.
func look(cam: Vector3) -> bool:
	var d := world.data
	var h := d.height_at(cam.x, cam.z)
	var open := d.water_level_at(cam.x, cam.z, h)
	if open == WorldData.SEA_LEVEL and absf(cam.y) < 4.0:
		open += wave_at(cam.x, cam.z)
	var level := SeaAir.level_at(cam, open)
	under = cam.y < level - 0.05
	# The sun only fades with the real depth, also in a cave full of air.
	world.env.water_over = maxf(open - cam.y, 0.0) if under or level != open else 0.0
	if under:
		var sea := h < WorldData.SEA_LEVEL - 0.5 and d.water_level_at(cam.x, cam.z, h) == WorldData.SEA_LEVEL
		var bog := d.biome_weight(cam.x, cam.z, WorldData.Biome.SWAMP)
		var day := world.env.daylight
		var shallow := (Color(0.055, 0.155, 0.165) if sea else Color(0.07, 0.13, 0.09)).lerp(Color(0.055, 0.06, 0.02), bog)
		_mat.set_shader_parameter("level", level)
		_mat.set_shader_parameter("density", lerpf(0.046 if sea else 0.12, 0.42, bog) * (1.0 + world.env.state.storm * 0.5))
		_mat.set_shader_parameter("shallow", _rgb(shallow * lerpf(0.10, 1.0, day)))
		_mat.set_shader_parameter("deep", _rgb(Color(0.0045, 0.0145, 0.026) * lerpf(0.35, 1.0, day)))
		_mat.set_shader_parameter("sun_dir", world.env.sun_direction)
		_mat.set_shader_parameter("sun", _rgb(Color(1.0, 0.95, 0.85) * smoothstep(0.35, 0.9, day) * float(world.env.state.dim)) if level == open else Vector3.ZERO)
		_mat.set_shader_parameter("ink", ink)
		var t := shallow * lerpf(0.10, 1.0, day)
		RenderingServer.global_shader_parameter_set("under_tint", Color(t.r, t.g, t.b, 1.0))
	_quad.visible = under
	_specks.emitting = under
	_specks.visible = under
	_specks.global_position = cam
	if under != _was:
		_was = under
		if not under:
			RenderingServer.global_shader_parameter_set("under_tint", Color(0, 0, 0, 0))
		if world.ready_to_play:
			world.gameplay.sound(&"splash", cam, -6.0)
	return under


func _rgb(c: Color) -> Vector3:
	return Vector3(c.r, c.g, c.b)


func _process(delta: float) -> void:
	if world == null:
		return
	ink = move_toward(ink, 0.0, delta * 0.10)
	var p := world.player
	_bubbles.emitting = p.underwater and fmod(Time.get_ticks_msec() * 0.001, 4.2) < 1.3
	_bubbles.global_position = p.global_position + Vector3(0, 1.55, 0)
