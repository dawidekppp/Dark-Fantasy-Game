class_name Giant
extends Creature
## The body of something taller than trees. It moves over the averaged ground instead of through the physics engine, its feet
## are solid while the player is near, every step is heard and leaves a print, and a blow lands on a place, not on a person.
## Decisions come from GiantBrain. Giants (the director) creates it.

signal stepped(foot: Vector3, side: float, strength: float)     ## A foot came down.
signal struck_ground(at: Vector3, radius: float)
signal called(kind: String)

const FEET: Array[String] = ["fd.L", "fd.R", "hd.L", "hd.R"]
const SOLID_NEAR := 75.0            ## Legs get colliders when the player is this close.

var plan := {}                      ## What Giants decided and what is saved: route, state, cuts.
var info := {}                      ## Entry of data/expeditions/giants.json.
var route: Array[Vector3] = []
var buried := false                 ## Travelling under the ground.
var blow_radius := 5.0
var lying := false                  ## Asleep or dead: the bulk is an obstacle.

var _skel: Skeleton3D
var _feet := PackedInt32Array()
var _rest_y := PackedFloat32Array()
var _down := PackedByteArray()
var _legs: Array[AnimatableBody3D] = []
var _bulk: AnimatableBody3D
var _aim := Vector3.ZERO            ## Where the blow will land. Follows the target, then stays.
var _strike_total := 1.0
var _crush := 0.0
var _pitch := 0.0
var _roll := 0.0
var _cuts: Array[Hotspot] = []
var _puffs: Array[GPUParticles3D] = []
var _puff := 0
var _lamp: OmniLight3D


func setup_giant(species: SpeciesDef, world: WorldData, ecosystem: Ecosystem, group: Herd, the_plan: Dictionary, about: Dictionary) -> void:
	plan = the_plan
	info = about
	setup(species, species.models[0], world, ecosystem, group, 1.0)
	collision_layer = 0
	collision_mask = 0
	for cs in find_children("*", "CollisionShape3D", false, false):
		(cs as CollisionShape3D).disabled = true
	for p: Array in plan.route:
		route.append(Vector3(p[0], p[1], p[2]))
	_anim.playback_default_blend_time = 0.7
	_skel = _model.find_children("*", "Skeleton3D", true, false)[0]
	for f in FEET:
		var i := _skel.find_bone(f)
		if i >= 0:
			_feet.append(i)
			_rest_y.append(_skel.get_bone_global_rest(i).origin.y)
			_down.append(1)
	blow_radius = 4.2 + def.damage * 0.03
	if _voice:
		_voice.max_distance = 1500.0
		_voice.unit_size = 95.0
		_voice.attenuation_filter_cutoff_hz = 1800.0   # Far away only the low part of the voice arrives.
		_voice.position.y = def.height * 0.7
	_voice_wait = randf_range(25.0, 70.0)
	if def.size_class == SpeciesDef.Size.LEGENDARY:   # Its own light, enough to find it in a forest at night.
		_lamp = OmniLight3D.new()
		_lamp.light_color = Color(1.0, 0.42, 0.14) if is_worm() else Color(0.62, 0.78, 1.0)
		_lamp.omni_range = 34.0
		_lamp.omni_attenuation = 1.3
		_lamp.light_energy = 0.0
		_lamp.distance_fade_enabled = true
		_lamp.distance_fade_begin = 220.0
		_lamp.top_level = true
		add_child(_lamp)
	brain = GiantBrain.new(self)


func is_worm() -> bool:
	return def.id == &"cinderwyrm"


## Where a sword would touch it: the nearest foot, or the trunk of the wyrm.
func hit_point(from: Vector3) -> Vector3:
	if lying or _feet.is_empty() or is_worm():
		return global_position
	var best := global_position
	var bd := INF
	for i in _feet:
		var p := foot(i)
		var d := Vector2(p.x - from.x, p.z - from.z).length_squared()
		if d < bd:
			bd = d
			best = p
	return Vector3(best.x, global_position.y, best.z)


func hit_radius() -> float:
	return def.radius if lying or is_worm() else def.radius * 0.24 + 0.4


## The same for a thrust from a boat or out of the water: a leg is as tall as the attacker needs it.
func nearest_point(from: Vector3) -> Vector3:
	var p := hit_point(from)
	return Vector3(p.x, clampf(from.y, p.y, p.y + def.height * 0.5), p.z)


func girth() -> float:
	return hit_radius()


func can_be_hit() -> bool:
	return not buried


func foot(bone: int) -> Vector3:
	return _skel.global_transform * _skel.get_bone_global_pose(bone).origin


# ---------------------------------------------------------------- movement

func _physics_process(delta: float) -> void:
	if (eco.get_parent() as World).ready_to_play:   # Nothing stirs behind the loading screen.
		super(delta)


func place(p: Vector3, facing: float) -> void:
	super(p, facing)
	_model.basis = Basis(Vector3.UP, yaw).scaled(Vector3.ONE * def.model_scale)


func _move(delta: float) -> void:
	var clip := _gait_clip()
	var want := natural_speed(clip) if clip != "" else 0.0
	if lying or _once != "" and _once != "attack" or _strike_at >= 0.0:
		want = 0.0
	if not lying and not (_once in ["roar", "wake", "hurt", "rise", "dive"]):
		var turn := def.turn_rate * delta * (1.6 if _strike_at > 0.0 else 1.0)
		var off := angle_difference(yaw, atan2(heading.x, heading.z))
		yaw = wrapf(yaw + clampf(off, -turn, turn), -PI, PI)
		if absf(off) > 0.9:
			want *= 0.5
		if want == 0.0 and absf(off) > 0.35 and _once == "" and not is_worm():   # It treads round on the spot.
			want = natural_speed("walk") * 0.3
	speed = move_toward(speed, want, delta * maxf(natural_speed("walk"), 2.0) * 0.6)
	var p := global_position + forward() * speed * delta
	var reach := def.radius * 0.9
	var f := forward() * reach
	var s := Vector3(f.z, 0, -f.x) * 0.5
	var front := data.height_at(p.x + f.x, p.z + f.z)
	var back := data.height_at(p.x - f.x, p.z - f.z)
	var left := data.height_at(p.x + s.x, p.z + s.z)
	var right := data.height_at(p.x - s.x, p.z - s.z)
	var mid := data.height_at(p.x, p.z)
	var ground := mid if is_worm() else (front + back + left + right + mid * 2.0) / 6.0
	var ease_ := clampf(delta * 1.4, 0.0, 1.0)
	p.y = lerpf(global_position.y, ground, clampf(delta * 2.5, 0.0, 1.0)) if absf(global_position.y - ground) < 12.0 else ground
	global_position = p
	depth = data.water_level_at(p.x, p.z, mid) - mid
	if not is_worm():
		_pitch = lerpf(_pitch, clampf(atan2(back - front, reach * 2.0), -0.24, 0.24) * 0.8, ease_)
		_roll = lerpf(_roll, clampf(atan2(right - left, reach), -0.16, 0.16) * 0.7, ease_)
	_model.basis = (Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, _pitch) * Basis(Vector3.BACK, -_roll)).scaled(Vector3.ONE * def.model_scale)
	if _strike_at > _strike_total * 0.42 and is_instance_valid(_strike_target):   # The blow follows, then it is committed.
		_aim = _aim.lerp(_reachable(_strike_target.global_position), clampf(delta * 3.0, 0.0, 1.0))
		heading = Vector3(_aim.x - p.x, 0, _aim.z - p.z).normalized()
	_crush = maxf(_crush - delta, 0.0)
	var near := eco.player and p.distance_to(eco.player.global_position) < SOLID_NEAR
	_solid(near)
	if near or lod.level <= CreatureLod.Level.MIDDLE:
		_watch_feet()


## Legs that can be walked into. They exist only while somebody is near enough to do so.
func _solid(near: bool) -> void:
	var body_wanted := near and (lying or is_worm() and not buried)
	if body_wanted and _bulk == null:
		_bulk = AnimatableBody3D.new()
		_bulk.sync_to_physics = false
		_bulk.collision_mask = 0
		var cs := CollisionShape3D.new()
		var c := CapsuleShape3D.new()
		if is_worm() and not dead:
			c.radius = 2.3
			c.height = def.height
			cs.position.y = def.height * 0.4
		else:
			c.radius = def.radius * 0.62
			c.height = maxf(def.radius * 3.0, c.radius * 2.1)
			cs.rotation.x = PI * 0.5
			cs.position.y = c.radius * 0.35
		cs.shape = c
		_bulk.add_child(cs)
		add_child(_bulk)
	elif not body_wanted and _bulk:
		_bulk.queue_free()
		_bulk = null
	if _bulk:
		_bulk.rotation.y = yaw
	var legs_wanted := near and not lying and not is_worm()
	if legs_wanted and _legs.is_empty():
		for i in _feet.size():
			var b := AnimatableBody3D.new()
			b.sync_to_physics = false
			b.collision_mask = 0
			var cs := CollisionShape3D.new()
			var c := CapsuleShape3D.new()
			c.radius = hit_radius() * 0.72
			c.height = def.height * 0.3
			cs.shape = c
			cs.position.y = c.height * 0.5 - c.radius * 0.4
			b.add_child(cs)
			b.top_level = true
			add_child(b)
			_legs.append(b)
	elif not legs_wanted and not _legs.is_empty():
		for b in _legs:
			b.queue_free()
		_legs.clear()
	for i in _legs.size():
		_legs[i].global_position = foot(_feet[i])


func _watch_feet() -> void:
	if is_worm() or lying:
		return
	for i in _feet.size():
		var lift := (_skel.get_bone_global_pose(_feet[i]).origin.y - _rest_y[i]) * def.model_scale
		if _down[i] == 0 and lift < 0.35:
			_down[i] = 1
			_plant(foot(_feet[i]), 1.0 if i % 2 == 0 else -1.0)
		elif _down[i] == 1 and lift > 0.9:
			_down[i] = 0


func _plant(at: Vector3, side: float) -> void:
	var h := data.height_at(at.x, at.z)
	var p := Vector3(at.x, h, at.z)
	var strength := def.footfall * (1.35 if speed > natural_speed("walk") * 1.3 else 1.0)
	eco.heavy_step.emit(p, strength)
	stepped.emit(p, side, strength)
	if data.water_level_at(p.x, p.z, h) < h:
		puff(p, 0.7 + strength * 0.5)
	# Being under a foot hurts, but the edge of it only pushes.
	var who := eco.player
	if who and _crush <= 0.0:
		var d := Vector2(who.global_position.x - p.x, who.global_position.z - p.z).length()
		if d < hit_radius() + 0.5 and absf(who.global_position.y - h) < 2.5:
			_crush = 2.0
			who.take_hit(minf(22.0, maxf(who.health - 5.0, 0.0)), p + Vector3(0.1, 0, 0), "Trodden on by %s" % _by())


## Dust that a step, a blow or the wyrm throws up. A handful of emitters is used in turn.
func puff(at: Vector3, strength: float) -> void:
	if at.distance_to(eco.focus) > 420.0:
		return
	if _puffs.is_empty():
		for i in 6:
			_puffs.append(_make_puff())
	var p := _puffs[_puff]
	_puff = (_puff + 1) % _puffs.size()
	p.global_position = at + Vector3(0, 0.3, 0)
	p.scale = Vector3.ONE * clampf(strength, 0.4, 3.5)
	p.restart()
	p.emitting = true


func _make_puff() -> GPUParticles3D:
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	m.emission_ring_axis = Vector3.UP
	m.emission_ring_radius = 1.5
	m.emission_ring_inner_radius = 0.6
	m.emission_ring_height = 0.2
	m.direction = Vector3.UP
	m.spread = 70.0
	m.initial_velocity_min = 0.8
	m.initial_velocity_max = 2.6
	m.radial_velocity_min = 1.0
	m.radial_velocity_max = 2.4
	m.gravity = Vector3(0, -0.7, 0)
	m.damping_min = 0.8
	m.damping_max = 1.6
	m.scale_min = 0.7
	m.scale_max = 1.6
	m.angle_max = 360.0
	var g := Gradient.new()
	var b := Biomes.of(data.biome_at(global_position.x, global_position.z)).ground_tint
	var tone := Color(0.40, 0.35, 0.29).lerp(b, 0.35)
	if def.id == &"rimefang":
		tone = Color(0.82, 0.86, 0.9)
	g.offsets = PackedFloat32Array([0.0, 0.15, 1.0])
	g.colors = PackedColorArray([Color(tone, 0.0), Color(tone, 0.42), Color(tone, 0.0)])
	var gt := GradientTexture1D.new()
	gt.gradient = g
	m.color_ramp = gt
	var q := QuadMesh.new()
	q.size = Vector2(2.2, 2.2)
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.billboard_keep_scale = true
	mat.vertex_color_use_as_albedo = true
	mat.albedo_texture = Effects.soft_dot()
	q.material = mat
	var p := GPUParticles3D.new()
	p.process_material = m
	p.draw_pass_1 = q
	p.amount = 22
	p.lifetime = 2.4
	p.one_shot = true
	p.explosiveness = 0.9
	p.emitting = false
	p.local_coords = false
	p.top_level = true
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.visibility_aabb = AABB(Vector3(-9, -2, -9), Vector3(18, 12, 18))
	add_child(p)
	return p


func _animate(delta: float) -> void:
	_seen = true   # Its steps count even when nobody looks.
	_flash = maxf(_flash - delta * 4.0, 0.0)
	for mi in _meshes:
		mi.set_instance_shader_parameter("flash", _flash * 0.5)
	if _lamp:
		_lamp.light_energy = move_toward(_lamp.light_energy, 0.0 if buried or not eco.night else 5.5, delta * 3.0)
		_lamp.global_position = _skel.global_transform * _skel.get_bone_global_pose(_skel.find_bone("s8" if is_worm() else "chest")).origin + forward() * (def.radius + 2.0)
	_voice_wait -= delta
	if _voice_wait < 0.0:
		_voice_wait = randf_range(55.0, 130.0)
		if not lying and not buried and (brain as GiantBrain).at_ease():
			say("call", 2.0)
	if _once != "":
		return
	if buried:
		_play("walk")
		return
	if speed > 0.25:
		var clip := "run" if gait == &"run" and speed > natural_speed("walk") * 1.15 else ("stalk" if gait == &"stalk" and has_clip("stalk") else "walk")
		_play(clip)
		_anim.speed_scale = clampf(speed / maxf(natural_speed(clip), 0.05), 0.4, 1.35)
	else:
		_anim.speed_scale = 1.0
		_play(stance if has_clip(stance) else "idle")


func _play(clip: String) -> void:
	if _anim.current_animation != clip:
		_anim.play(clip, 3.5 if clip == "sleep" else -1.0)


func say(kind: String, db := 0.0) -> void:
	super(kind, db)
	called.emit(kind)


# ---------------------------------------------------------------- fighting

func _reachable(p: Vector3) -> Vector3:
	var to := Vector3(p.x - global_position.x, 0, p.z - global_position.z)
	var d := clampf(to.length(), 2.0, def.radius + def.reach)
	var q := global_position + to.normalized() * d
	return Vector3(q.x, data.height_at(q.x, q.z), q.z)


## The whole wind-up of the clip is the warning. The point is fixed after a good half of it.
func strike(target: Node3D) -> void:
	super(target)
	_strike_total = _strike_at
	_aim = _reachable(target.global_position)


func _land_strike() -> void:
	puff(_aim, 2.4)
	eco.heavy_step.emit(_aim, 2.0)
	struck_ground.emit(_aim, blow_radius)
	for c: Creature in eco.creatures.duplicate():
		if is_instance_valid(c) and c != self and not c.dead and not c is Giant and c.global_position.distance_to(_aim) < blow_radius + c.radius():
			c.take_hit(def.damage * 2.0, self)
	blow(_aim, def.damage)


## Hurts the player inside the circle: full in the middle, half at the edge. It never takes a healthy person down at once.
func blow(at: Vector3, damage: float) -> bool:
	var who := eco.player
	if who == null or not eco.player_present:
		return false
	var d := Vector2(who.global_position.x - at.x, who.global_position.z - at.z).length()
	if d > blow_radius or absf(who.global_position.y - at.y) > 6.0:
		return false
	var amount := damage * lerpf(1.0, 0.5, smoothstep(blow_radius * 0.35, blow_radius, d))
	if who.health > 55.0:
		amount = minf(amount, who.health - 8.0)
	return who.take_hit(amount, at if d > 0.3 else global_position, "Killed by %s" % _by())


func _by() -> String:
	return def.title if def.title.begins_with("The ") else "a %s" % def.title.to_lower() if not def.title[0] in ["A", "E"] else "an %s" % def.title.to_lower()


func take_hit(amount: float, from: Node3D) -> void:
	if dead or buried:
		return
	health -= amount
	_flash = 1.0
	if health <= 0.0:
		_die()
		return
	brain.on_hurt(from)
	if randf() < 0.25:
		say("hurt")


func _die() -> void:
	super()
	remove_from_group("interactable")   # The carcass is cut at several places instead.
	lying = true
	_strike_at = -1.0
	plan.dead = true
	plan.cuts = _portions()
	get_tree().create_timer(3.4, false).timeout.connect(func() -> void:
		eco.heavy_step.emit(global_position, 2.6)
		for i in 5:
			puff(global_position + Vector3(sin(i * 1.25), 0, cos(i * 1.25)) * def.radius, 3.0))
	_make_cuts()


## Splits everything it yields over the places where the carcass can be reached.
func _portions() -> Array:
	var piles: Array = [{}, {}, {}, {}, {}]
	var n := 0
	for id: StringName in def.drops:
		var d: Vector3 = def.drops[id]
		if randf() <= d.z:
			for i in randi_range(int(d.x), int(d.y)):
				var pile: Dictionary = piles[n % piles.size()]
				pile[String(id)] = int(pile.get(String(id), 0)) + 1
				n += 1
	return piles


func _make_cuts() -> void:
	for i in (plan.cuts as Array).size():
		var a := yaw + i * TAU / (plan.cuts as Array).size()
		var p := global_position + Vector3(sin(a), 0, cos(a)) * def.radius * (1.15 if i % 2 == 0 else 0.95)
		p.y = data.height_at(p.x, p.z)
		var h := Hotspot.make(self, Vector3(2.4, 2.0, 2.4), Vector3(0, 1.0, 0), _cut_prompt.bind(i), _cut.bind(i))
		h.top_level = true
		h.global_position = p
		h.hold = 2.4
		h.tool = "hammer"
		_cuts.append(h)


func _cut_prompt(i: int) -> String:
	return "" if (plan.cuts[i] as Dictionary).is_empty() else "Cut into the %s" % def.title.trim_prefix("The ").to_lower()


func _cut(i: int) -> void:
	var pile: Dictionary = plan.cuts[i]
	if pile.is_empty():
		return
	plan.cuts[i] = {}
	drop(pile, _cuts[i].global_position)


func drop(pile: Dictionary, at: Vector3) -> void:
	var g: Gameplay = (eco.get_parent() as World).gameplay
	var n := 0
	for id: String in pile:
		var a := n * 2.4
		g.drop_item(StringName(id), int(pile[id]), at + Vector3(cos(a) * 0.9, 0.4, sin(a) * 0.9), 0.7)
		n += 1


## What is left of it stays for the whole expedition.
func _rest(delta: float) -> void:
	_flash = maxf(_flash - delta * 4.0, 0.0)
	for mi in _meshes:
		mi.set_instance_shader_parameter("flash", _flash * 0.5)
	speed = 0.0
	if _lamp:
		_lamp.light_energy = move_toward(_lamp.light_energy, 0.0, delta)
	_solid(eco.player and global_position.distance_to(eco.player.global_position) < SOLID_NEAR)


## A loaded game finds the carcass where it fell.
func lie_dead() -> void:
	dead = true
	health = 0.0
	lying = true
	buried = false
	_model.visible = true
	_anim.play("die", 0.0)
	_anim.seek(_anim.get_animation("die").length - 0.05, true)
	_make_cuts()


## The wyrm under the ground is not drawn at all.
func bury(on: bool) -> void:
	buried = on
	_model.visible = not on
