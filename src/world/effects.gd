class_name Effects
extends RefCounted
## Shared fire, smoke and spark effects. Materials and meshes are created once.

static var _flame_mat: ShaderMaterial
static var _soft: GradientTexture2D
static var _smoke_process: ParticleProcessMaterial
static var _smoke_mesh: QuadMesh
static var _spark_process: ParticleProcessMaterial
static var _spark_mesh: QuadMesh


static func loop(file: String) -> AudioStreamWAV:
	var s: AudioStreamWAV = load("res://assets/audio/%s.wav" % file)
	s.loop_mode = AudioStreamWAV.LOOP_FORWARD
	s.loop_end = int(s.get_length() * s.mix_rate)
	return s


static func soft_dot() -> GradientTexture2D:
	if _soft == null:
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.35, 0.7, 1.0])
		g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.62), Color(1, 1, 1, 0.15), Color(1, 1, 1, 0)])
		_soft = GradientTexture2D.new()
		_soft.gradient = g
		_soft.fill = GradientTexture2D.FILL_RADIAL
		_soft.fill_from = Vector2(0.5, 0.5)
		_soft.fill_to = Vector2(0.5, 0.0)
		_soft.width = 64
		_soft.height = 64
	return _soft


static func flame(size: Vector2) -> MeshInstance3D:
	if _flame_mat == null:
		_flame_mat = ShaderMaterial.new()
		_flame_mat.shader = load("res://shaders/flame.gdshader")
		_flame_mat.set_shader_parameter("noise_tex", load("res://assets/textures/noise_rgb.png"))
	var q := QuadMesh.new()
	q.size = size
	q.center_offset = Vector3(0, size.y * 0.5, 0)
	var m := MeshInstance3D.new()
	m.mesh = q
	m.material_override = _flame_mat
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.visibility_range_end = 160.0
	m.extra_cull_margin = 0.5
	return m


static func sparks() -> GPUParticles3D:
	if _spark_process == null:
		_spark_process = ParticleProcessMaterial.new()
		_spark_process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
		_spark_process.emission_sphere_radius = 0.18
		_spark_process.direction = Vector3.UP
		_spark_process.spread = 22.0
		_spark_process.initial_velocity_min = 0.6
		_spark_process.initial_velocity_max = 1.5
		_spark_process.gravity = Vector3(0, 0.3, 0)
		_spark_process.turbulence_enabled = true
		_spark_process.turbulence_noise_strength = 0.6
		_spark_mesh = QuadMesh.new()
		_spark_mesh.size = Vector2(0.014, 0.014)
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		m.albedo_color = Color(4.0, 1.5, 0.4)
		_spark_mesh.material = m
	var p := GPUParticles3D.new()
	p.process_material = _spark_process
	p.draw_pass_1 = _spark_mesh
	p.amount = 9
	p.lifetime = 1.3
	p.randomness = 0.7
	p.visibility_range_end = 30.0
	p.visibility_aabb = AABB(Vector3(-1, -0.2, -1), Vector3(2, 3, 2))
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p


static func chimney_smoke() -> GPUParticles3D:
	if _smoke_process == null:
		_smoke_process = ParticleProcessMaterial.new()
		_smoke_process.direction = Vector3.UP
		_smoke_process.spread = 9.0
		_smoke_process.initial_velocity_min = 0.7
		_smoke_process.initial_velocity_max = 1.1
		_smoke_process.angle_min = -180.0
		_smoke_process.angle_max = 180.0
		_smoke_process.scale_min = 0.8
		_smoke_process.scale_max = 1.3
		var grow := Curve.new()
		grow.add_point(Vector2(0, 0.18))
		grow.add_point(Vector2(1, 1.0))
		var gt := CurveTexture.new()
		gt.curve = grow
		_smoke_process.scale_curve = gt
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.12, 0.5, 1.0])
		g.colors = PackedColorArray([Color(0.62, 0.60, 0.58, 0.0), Color(0.62, 0.60, 0.58, 0.34), Color(0.7, 0.7, 0.7, 0.15), Color(0.75, 0.76, 0.78, 0.0)])
		var t := GradientTexture1D.new()
		t.gradient = g
		_smoke_process.color_ramp = t
		_smoke_mesh = QuadMesh.new()
		_smoke_mesh.size = Vector2(2.6, 2.6)
		var m := StandardMaterial3D.new()
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
		m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		m.billboard_keep_scale = true
		m.vertex_color_use_as_albedo = true
		m.albedo_texture = soft_dot()
		m.disable_receive_shadows = true
		_smoke_mesh.material = m
	var p := GPUParticles3D.new()
	p.process_material = _smoke_process
	p.draw_pass_1 = _smoke_mesh
	p.amount = 20
	p.lifetime = 8.0
	p.preprocess = 8.0
	p.visibility_range_end = 420.0
	p.visibility_aabb = AABB(Vector3(-14, -1, -14), Vector3(28, 16, 28))
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p


## Smoke leans with the wind.
static func set_wind(wind: Vector3) -> void:
	if _smoke_process:
		_smoke_process.gravity = wind * 0.32 + Vector3(0, 0.03, 0)
