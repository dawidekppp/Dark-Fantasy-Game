class_name SeaFx
extends RefCounted
## Splashes, spouts, foam rings and clouds of ink. Every effect frees itself.


static func _burst(parent: Node, at: Vector3, amount: int, life: float, size: float, speed: Vector2, spread: float, tint: Color, gravity: float, radius: float, dir := Vector3.UP, one_shot := true) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	m.emission_sphere_radius = radius
	m.direction = dir
	m.spread = spread
	m.initial_velocity_min = speed.x
	m.initial_velocity_max = speed.y
	m.gravity = Vector3(0, gravity, 0)
	m.scale_min = 0.5
	m.scale_max = 1.5
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	var gt := GradientTexture1D.new()
	gt.gradient = g
	m.color_ramp = gt
	p.process_material = m
	var q := QuadMesh.new()
	q.size = Vector2.ONE * size
	var s := StandardMaterial3D.new()
	s.vertex_color_use_as_albedo = true
	s.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX if tint.v > 0.3 else BaseMaterial3D.SHADING_MODE_UNSHADED
	s.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	s.albedo_texture = Effects.soft_dot()
	s.albedo_color = tint
	s.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	q.material = s
	p.draw_pass_1 = q
	p.amount = amount
	p.lifetime = life
	p.one_shot = one_shot
	p.explosiveness = 0.85 if one_shot else 0.0
	p.visibility_aabb = AABB(Vector3.ONE * -14.0, Vector3.ONE * 28.0)
	parent.add_child(p)
	p.global_position = at
	p.emitting = true
	if one_shot:
		p.get_tree().create_timer(life + 0.4, false).timeout.connect(p.queue_free)
	return p


static func splash(parent: Node, at: Vector3, big := 1.0) -> void:
	_burst(parent, Vector3(at.x, 0.05, at.z), int(50 * sqrt(big)), 0.9 + 0.35 * big, 0.28 * sqrt(big), Vector2(2.5, 6.5) * sqrt(big), 32.0, Color(0.85, 0.92, 0.94, 0.7), -9.8, 0.5 * big)
	foam(parent, at, 1.8 * big)


static func foam(parent: Node, at: Vector3, r: float) -> void:
	_burst(parent, Vector3(at.x, 0.12, at.z), 26, 2.4, 0.9 * sqrt(r), Vector2(0.6, 1.6) * sqrt(r), 90.0, Color(0.85, 0.92, 0.92, 0.35), 0.0, r * 0.5)


static func spout(parent: Node, at: Vector3) -> void:
	_burst(parent, at, 90, 2.2, 0.8, Vector2(5.0, 8.5), 11.0, Color(0.9, 0.95, 0.97, 0.4), -4.5, 0.25)


static func blood(parent: Node, at: Vector3, big := 1.0) -> void:
	_burst(parent, at, 22, 2.6, 0.7 * big, Vector2(0.2, 0.8), 180.0, Color(0.16, 0.012, 0.01, 0.45), 0.05, 0.3 * big)


static func ink(parent: Node, at: Vector3, r := 5.0) -> void:
	_burst(parent, at, 60, 9.0, r * 0.9, Vector2(0.4, 1.8), 180.0, Color(0.006, 0.006, 0.01, 0.75), 0.02, r * 0.4)


## Air rising through the water in a wide ring. The sea boils before the kraken comes.
static func boil(parent: Node, r: float) -> GPUParticles3D:
	var p := _burst(parent, Vector3.ZERO, 130, 1.5, 0.42, Vector2(0.4, 1.7), 25.0, Color(0.86, 0.93, 0.93, 0.55), -2.4, r, Vector3.UP, false)
	(p.process_material as ParticleProcessMaterial).emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	(p.process_material as ParticleProcessMaterial).emission_ring_axis = Vector3.UP
	(p.process_material as ParticleProcessMaterial).emission_ring_radius = r
	(p.process_material as ParticleProcessMaterial).emission_ring_inner_radius = r * 0.25
	(p.process_material as ParticleProcessMaterial).emission_ring_height = 0.1
	return p
