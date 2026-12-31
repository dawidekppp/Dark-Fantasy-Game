class_name Player
extends CharacterBody3D
## Third-person controller: walk, run, sprint, jump, slide on steep ground, wade, swim and dive.

signal died(reason: String)
signal footstep(surface: StringName, loudness: float)
signal struck(amount: float, from: Vector3)

enum Mode { GROUND, SWIM }

const WALK := 1.9
const RUN := 4.4
const SPRINT := 7.4
const SWIM := 2.3
const SWIM_FAST := 3.5
const JUMP := 5.4
const GRAVITY := 17.0
const SWIM_DEPTH := 1.32         ## Water above the feet before the player floats.
const PROPS: Array[String] = ["Prop_sword", "Prop_knife", "Prop_ladle", "Prop_hammer", "Prop_broom"]
const EDGE := 3640.0             ## Open-sea currents push back beyond this distance from the centre.

var data: WorldData
var health := 100.0
var stamina := 100.0
var breath := 100.0
var mode := Mode.GROUND
var biome := 0
var water_level := -INF
var swell := 0.0                 ## Height of the wave at the player, set by World.
var underwater := false
var in_current := false
var lantern_on := false
var controls_enabled := true
var god_mode := false
var animator: PlayerAnimator
var combat := PlayerCombat.new()
var load_factor := 1.0           ## Set by Gameplay: heavy packs, full arms and carts slow the player.
var arms_full := false
var seat: Node3D                 ## A Boat while the player sits in one.
var lungs := 1.0                 ## Speed at which breath runs out. Set by Tonics: hoods and draughts.
var fins := 1.0                  ## Swimming speed, set by Tonics.
var sea_lamp := false            ## The lantern burns under water as well.
var cover := 1.0                 ## The same for shields and armour in the pack, see Arms.
var resist := 1.0                ## Share of a blow that comes through. Set by Tonics.

var _rig: CameraRig
var _model: Node3D
var _lantern := OmniLight3D.new()
var _coyote := 0.0
var _jump_buffer := 0.0
var _fall_speed := 0.0
var presence := 1.0                ## How far animals notice the player, 1 = as usual.
var tread := 1.0                   ## Better boots (Gear).
var lamp := 1.0                    ## Better lantern (Gear).
var _exhausted := false
var _step := 0.0
var _hurt_pause := 0.0
var _yaw := 0.0
var _wish := Vector3.ZERO
var _tools: Array[Node] = []
var _lean := 0.0
var _push := Vector3.ZERO         ## Knock-back from heavy hits.


func setup(world: WorldData, rig: CameraRig) -> void:
	data = world
	_rig = rig


func _ready() -> void:
	collision_layer = 2
	collision_mask = 1
	floor_max_angle = deg_to_rad(46.0)
	floor_snap_length = 0.45
	var shape := CapsuleShape3D.new()
	shape.radius = 0.3
	shape.height = 1.78
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.position.y = 0.89
	add_child(cs)
	_model = PersonLook.build(PersonLook.player(), PROPS)
	add_child(_model)
	for mi: MeshInstance3D in _model.find_children("*", "MeshInstance3D", true, false):
		mi.layers = 2
	_lantern.shadow_caster_mask = 0xFFFFFFFF & ~2   # The lantern does not throw the player's own shadow.
	animator = PlayerAnimator.new(_model)
	for n: Node3D in _model.find_children("Prop_*", "MeshInstance3D", true, false):
		n.visible = false
		_tools.append(n)
	combat.setup(self, _model.find_child("Prop_sword", true, false))
	add_child(combat)
	_lantern.position = Vector3(-0.25, 0.9, 0.25)
	_lantern.light_color = Color(1.0, 0.66, 0.34)
	_lantern.omni_range = 15.0
	_lantern.omni_attenuation = 1.2
	_lantern.light_energy = 0.0
	_lantern.shadow_enabled = true
	_model.add_child(_lantern)


func teleport(p: Vector3, yaw := 0.0) -> void:
	global_position = p
	velocity = Vector3.ZERO
	_fall_speed = 0.0
	_yaw = yaw
	_push = Vector3.ZERO
	_model.rotation.y = yaw
	reset_physics_interpolation()


## Node that turns with the body, for things carried in the arms.
func hold_model() -> Node3D:
	return _model


func facing() -> float:
	return _yaw


func turn_to(yaw: float) -> void:
	_yaw = yaw


## Where the player wants to go, in world space, and where the camera points.
func wish_direction() -> Vector3:
	return _wish


func aim_direction() -> Vector3:
	return Vector3(-sin(_rig.yaw), 0, -cos(_rig.yaw))


## Plays a clip once, or for `seconds` when it loops: reach, pickup, chop, stir, hammer, sweep, talk, ...
func play_action(clip: String, seconds := 0.0) -> float:
	if combat.is_busy() or mode == Mode.SWIM or health <= 0.0:
		return 0.0
	var tool: String = {chop = "Prop_knife", stir = "Prop_ladle", hammer = "Prop_hammer", sweep = "Prop_broom"}.get(clip, "")
	combat.draw(false)
	for n: Node3D in _tools:
		n.visible = n.name == tool
	return animator.action(clip, seconds)


func _unhandled_input(event: InputEvent) -> void:
	if not controls_enabled:
		return
	if seat:
		if event.is_action_pressed("lantern"):
			set_lantern(not lantern_on)
		else:
			combat.handle(event)
		return
	combat.handle(event)
	if event.is_action_pressed("jump"):
		_jump_buffer = 0.14
	elif event.is_action_pressed("lantern"):
		set_lantern(not lantern_on)


func set_lantern(on: bool) -> void:
	lantern_on = on


func _physics_process(delta: float) -> void:
	if data == null:
		return
	var p := global_position
	var ground := data.height_at(p.x, p.z)
	biome = data.biome_at(p.x, p.z, ground)
	water_level = SeaAir.level_at(p, data.water_level_at(p.x, p.z, ground))
	if water_level == WorldData.SEA_LEVEL:
		water_level += swell
	var depth := water_level - p.y
	underwater = depth > 1.62
	if seat:
		_ride(delta)
		return
	var wish := Vector3.ZERO
	var input := Vector2.ZERO
	if controls_enabled:
		input = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
		wish = (Basis(Vector3.UP, _rig.yaw) * Vector3(input.x, 0, input.y)).limit_length(1.0)
	_wish = wish
	if wish.length() > 0.1 and animator.current_action() != "" and not combat.is_busy():
		animator.cancel()   # Walking away ends work and gestures.
	if mode == Mode.GROUND and depth > SWIM_DEPTH + 0.12:
		mode = Mode.SWIM
		_fall_speed = 0.0
		velocity.y *= 0.35
	elif mode == Mode.SWIM and (depth < SWIM_DEPTH - 0.18):
		mode = Mode.GROUND
	if mode == Mode.SWIM:
		_swim(delta, wish, depth)
	else:
		_walk(delta, wish, depth)
	_apply_vitals(delta, wish.length() > 0.1)
	var flat := Vector2(velocity.x, velocity.z)
	if wish.length() > 0.1 and not combat.is_busy():
		_yaw = lerp_angle(_yaw, atan2(wish.x, wish.z), 1.0 - exp(-delta * 11.0))
	_model.rotation.y = lerp_angle(_model.rotation.y, _yaw, 1.0 - exp(-delta * 22.0))
	# Divers point where they swim. The body turns about its middle.
	var lean := clampf(-atan2(velocity.y, maxf(flat.length(), 0.6)), -1.15, 1.15) if mode == Mode.SWIM and underwater and velocity.length() > 0.7 else 0.0
	_lean = lerpf(_lean, lean, 1.0 - exp(-delta * 5.0))
	_model.rotation.x = _lean
	_model.rotation.z = 0.0
	_model.position = Vector3(0, 1.1, 0) - _model.basis * Vector3(0, 1.1, 0) if absf(_lean) > 0.01 else Vector3.ZERO
	move_and_slide()
	_safety(ground)
	if health > 0.0:
		animator.update(delta, flat.length(), -velocity.y, is_on_floor(), mode == Mode.SWIM, _yaw, _stance())
	if animator.current_action() == "" and not combat.drawn:
		for n: Node3D in _tools:
			n.visible = false
	_footsteps(delta, flat.length(), depth)
	_lantern.light_energy = lerpf(_lantern.light_energy, (2.2 if not underwater else 3.4) * lamp if lantern_on and (sea_lamp or not underwater) else 0.0, delta * 8.0)
	_lantern.omni_range = 15.0 * lamp
	_lantern.visible = _lantern.light_energy > 0.02
	(MaterialLibrary.get_material("lantern_glow") as StandardMaterial3D).emission_energy_multiplier = _lantern.light_energy * 2.5


## The seat moves the player; walking, falling and swimming wait.
func _ride(delta: float) -> void:
	var t: Transform3D = seat.call("seat_transform")
	global_position = t.origin
	velocity = Vector3.ZERO
	mode = Mode.GROUND
	underwater = false
	_fall_speed = 0.0
	_wish = Vector3.ZERO
	_yaw = atan2(t.basis.z.x, t.basis.z.z)
	_model.rotation = t.basis.orthonormalized().get_euler()   # Leans with the boat.
	_model.rotation.y = _yaw
	_apply_vitals(delta, false)
	if health > 0.0:
		animator.update(delta, 0.0, 0.0, true, false, _yaw, "sit")
	for n: Node3D in _tools:
		n.visible = false
	_lantern.light_energy = lerpf(_lantern.light_energy, 2.2 * lamp if lantern_on else 0.0, delta * 8.0)
	_lantern.visible = _lantern.light_energy > 0.02


func _walk(delta: float, wish: Vector3, depth: float) -> void:
	var on_floor := is_on_floor()
	var sprinting := controls_enabled and Input.is_action_pressed("sprint") and not _exhausted and not arms_full and wish.length() > 0.5
	var speed := SPRINT if sprinting else (WALK if controls_enabled and Input.is_action_pressed("walk") else RUN)
	speed *= surface_factor(depth) * combat.move_factor() * load_factor * tread
	if sprinting and on_floor:
		stamina -= delta * 9.0
	if on_floor:
		if _fall_speed > 13.5:
			hurt((_fall_speed - 13.5) * 7.5, "The fall killed you")
		_fall_speed = 0.0
		_coyote = 0.12
	else:
		_coyote -= delta
		if is_on_wall() and get_wall_normal().y > 0.15:   # Sliding down a steep face scrapes off speed.
			velocity.y = maxf(velocity.y, -9.0)
			_fall_speed = minf(_fall_speed, 9.0)
		_fall_speed = maxf(_fall_speed, -velocity.y)
		velocity.y -= GRAVITY * delta * (1.25 if velocity.y < 0.0 else 1.0)
	_jump_buffer -= delta
	if _jump_buffer > 0.0 and _coyote > 0.0 and stamina > 6.0:
		velocity.y = JUMP * (0.75 if depth > 0.5 else 1.0)
		stamina -= 7.0
		_jump_buffer = 0.0
		_coyote = 0.0
	# Uphill costs speed so climbing feels heavy.
	if on_floor and wish.length() > 0.1:
		speed *= clampf(1.0 - get_floor_normal().dot(-wish.normalized()) * 0.55, 0.55, 1.08)
	var accel := (13.0 if wish.length() > 0.1 else 16.0) if on_floor else 3.0
	var flat := Vector3(velocity.x, 0, velocity.z)
	flat = flat.lerp(wish * speed, 1.0 - exp(-accel * delta)) if on_floor or wish.length() > 0.1 else flat
	if combat.dodge_velocity() != Vector3.ZERO:
		flat = combat.dodge_velocity()
	_push = _push.lerp(Vector3.ZERO, 1.0 - exp(-7.0 * delta))
	velocity.x = flat.x + _push.x * delta * 7.0
	velocity.z = flat.z + _push.z * delta * 7.0


func _swim(delta: float, wish: Vector3, depth: float) -> void:
	var fast := controls_enabled and Input.is_action_pressed("sprint") and not _exhausted
	var dir := wish
	if underwater and wish.length() > 0.1:   # Swim where the camera looks.
		dir = Basis(Vector3.UP, _rig.yaw) * Basis(Vector3.RIGHT, _rig.pitch) * (Basis(Vector3.UP, -_rig.yaw) * wish)
	var rise := 0.0
	if controls_enabled:
		rise = Input.get_action_strength("jump") - Input.get_action_strength("dive")
	var target := dir * (SWIM_FAST if fast else SWIM) * fins * (1.15 if underwater else 1.0)
	target.y += rise * (3.0 if fast else 2.3) * fins
	var float_y := water_level - SWIM_DEPTH
	if not underwater and rise >= 0.0 and depth < SWIM_DEPTH + 0.5:
		target.y = clampf((float_y - global_position.y) * 4.0, -2.0, 2.5)
	elif rise == 0.0 and wish.length() < 0.1:
		target.y += 0.35
	in_current = false
	var p := global_position
	if data.river_at(p.x, p.z).x < 12.0 and p.y > -6.0 and data.lake_at(p.x, p.z) < 0 and water_level - swell > 0.05:
		target += _river_flow(p) * 1.4
	var over := Vector3(clampf(absf(p.x) - EDGE, 0.0, 300.0) * -signf(p.x), 0, clampf(absf(p.z) - EDGE, 0.0, 300.0) * -signf(p.z))
	if over != Vector3.ZERO:
		in_current = true
		target += over.normalized() * minf(over.length() * 0.06, 9.0)
	velocity = velocity.lerp(target, 1.0 - exp(-3.2 * delta))
	stamina += delta * (-5.0 if fast and wish.length() > 0.1 else (-0.9 if wish.length() > 0.1 else 1.5))
	if stamina <= 0.0:
		hurt(3.0 * delta, "The cold water took you", false)


func _river_flow(p: Vector3) -> Vector3:
	var a := data.river_at(p.x, p.z).y
	var g := Vector3(data.river_at(p.x - 3.0, p.z).y - data.river_at(p.x + 3.0, p.z).y, 0, data.river_at(p.x, p.z - 3.0).y - data.river_at(p.x, p.z + 3.0).y)
	return g.limit_length(1.0) if a != 0.0 else Vector3.ZERO


## Mud, shallow water, sand and snow slow the player down.
func surface_factor(depth: float) -> float:
	var p := global_position
	var f := 1.0
	var swamp := data.biome_weight(p.x, p.z, WorldData.Biome.SWAMP)
	if swamp > 0.4 and p.y < 1.4:
		f = minf(f, lerpf(1.0, Biomes.of(WorldData.Biome.SWAMP).move_factor, smoothstep(1.4, 0.3, p.y)))
	f = minf(f, lerpf(1.0, Biomes.of(WorldData.Biome.FROZEN).move_factor, data.biome_weight(p.x, p.z, WorldData.Biome.FROZEN)))
	if depth > 0.15:
		f *= lerpf(0.9, 0.45, clampf(depth / SWIM_DEPTH, 0.0, 1.0))
	return f


func surface() -> StringName:
	var p := global_position
	if water_level - p.y > 0.08:
		return &"water"
	if data.biome_weight(p.x, p.z, WorldData.Biome.FROZEN) > 0.5 or p.y > 300.0:
		return &"snow"
	if get_floor_normal().y < 0.83 or biome in [WorldData.Biome.MOUNTAIN, WorldData.Biome.WASTELAND]:
		return &"stone"
	if biome == WorldData.Biome.SWAMP:
		return &"mud"
	return &"grass"


func _apply_vitals(delta: float, moving: bool) -> void:
	if mode == Mode.GROUND and not (moving and Input.is_action_pressed("sprint") and not _exhausted):
		stamina += delta * (9.0 if moving else 17.0)
	stamina = clampf(stamina, 0.0, 100.0)
	if stamina <= 0.5:
		_exhausted = true
	elif stamina > 22.0:
		_exhausted = false
	breath = clampf(breath + (delta * -2.2 * lungs if underwater else delta * 45.0), 0.0, 100.0)
	if breath <= 0.0:
		hurt(11.0 * delta, "You drowned", false)
	_hurt_pause -= delta
	if _hurt_pause <= 0.0:
		health = minf(health + delta * 1.3, 100.0) if health > 0.0 else 0.0


func hurt(amount: float, reason: String, _impact := true) -> void:
	if god_mode or health <= 0.0:
		return
	health -= amount
	_hurt_pause = 7.0
	if health <= 0.0:
		health = 0.0
		combat.reset()
		animator.action("die", 30.0)
		died.emit(reason)


## Where the diver looks: blows under water go up and down as well.
func look_direction() -> Vector3:
	return Basis(Vector3.UP, _rig.yaw) * Basis(Vector3.RIGHT, _rig.pitch) * Vector3.FORWARD


## A blow from a creature. Dodging avoids it, heavy blows throw the player back.
func take_hit(amount: float, from: Vector3, reason: String) -> bool:
	if combat.is_safe() or health <= 0.0:
		return false
	hurt(amount * resist * cover, reason)
	var away := (global_position - from) * Vector3(1, 0, 1)
	_push = away.normalized() * clampf(amount * 0.9, 4.0, 45.0)
	if amount > 30.0 and is_on_floor():
		velocity.y = 2.5
	struck.emit(amount, from)
	if health > 0.0:
		combat.flinch(amount > 14.0)
	return true


## Puts the player back on their feet after a death.
func revive(at_health: float) -> void:
	health = at_health
	stamina = 100.0
	breath = 100.0
	mode = Mode.GROUND
	combat.reset()
	animator.cancel()


func _stance() -> String:
	if arms_full:
		return "carry_idle"
	return "ready" if combat.drawn else "idle"


## Never let the player drop through a chunk that is still loading.
func _safety(ground: float) -> void:
	if global_position.y < ground - 2.5:
		global_position.y = ground + 0.4
		velocity.y = 0.0


func _footsteps(delta: float, speed: float, depth: float) -> void:
	if (is_on_floor() and speed > 0.6) or (mode == Mode.SWIM and speed > 0.5):
		_step += speed * delta
		var stride := 1.7 if mode == Mode.SWIM else lerpf(0.72, 1.55, clampf(speed / SPRINT, 0.0, 1.0))
		if _step > stride:
			_step = 0.0
			footstep.emit(&"water" if depth > 0.08 else surface(), clampf(speed / SPRINT, 0.25, 1.0))
