class_name PlayerCombat
extends Node
## Sword and dodge. Left mouse swings (a second click chains the return stroke), right mouse dodges.

signal swung(hit: bool)

const REACH := 1.75
const DAMAGE := 17.0
var strength := 1.0                ## Raised by a good blade in the pack, see Arms.
const SWING_COST := 11.0
const DODGE_COST := 20.0
const DODGE_SPEED := 8.2
const DODGE_TIME := 0.46
const DODGE_SAFE := 0.34            ## Seconds without damage at the start of a dodge.
const SHEATHE_AFTER := 9.0

var player: Player
var eco: Ecosystem
var drawn := false
var _swing := 0.0                   ## Seconds left in the current stroke.
var _hit_in := -1.0
var _second := false
var _buffered := false
var _dodge := 0.0
var _dodge_dir := Vector3.ZERO
var _rest := 0.0                    ## Pause until the next action.
var _since := 0.0
var _stagger := 0.0
var _sword: Node3D


func setup(who: Player, sword: Node3D) -> void:
	player = who
	_sword = sword
	if _sword:
		_sword.visible = false


func handle(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		if event.button_index == MOUSE_BUTTON_LEFT:
			attack()
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			dodge()


func attack() -> void:
	if player.health <= 0.0 or _dodge > 0.0 or _stagger > 0.0 or player.get("arms_full") == true:
		return
	if _swing > 0.0:
		_buffered = _swing < 0.45
		return
	if _rest > 0.0 or player.stamina < SWING_COST * 0.6:
		return
	player.stamina -= SWING_COST
	draw(true)
	_swing = player.animator.action("attack2" if _second else "attack1", 0.0, 1.15)
	_hit_in = _swing * 0.42
	_second = not _second
	_buffered = false
	var aim := player.aim_direction()
	if player.mode == Player.Mode.SWIM or player.seat:   # A thrust, straight at what the eye is on.
		if player.seat == null:
			player.turn_to(atan2(aim.x, aim.z))
		return
	if eco:
		var best := 3.6
		for c in eco.creatures:   # Turn towards whatever is close and roughly ahead.
			if is_instance_valid(c) and not c.dead:
				var to := (c.global_position - player.global_position) * Vector3(1, 0, 1)
				var d := to.length() - c.radius()
				if d < best and to.normalized().dot(aim) > 0.25:
					best = d
					aim = to.normalized()
	player.turn_to(atan2(aim.x, aim.z))


func dodge() -> void:
	if _dodge > 0.0 or _rest > 0.0 or player.mode != Player.Mode.GROUND or not player.is_on_floor() or player.stamina < DODGE_COST * 0.7 or player.health <= 0.0:
		return
	var dir := player.wish_direction()
	if dir.length() < 0.1:   # Without a direction the player hops back.
		dir = -Vector3(sin(player.facing()), 0, cos(player.facing()))
	else:
		player.turn_to(atan2(dir.x, dir.z))
	player.stamina -= DODGE_COST
	_dodge_dir = dir.normalized()
	_dodge = DODGE_TIME
	_rest = DODGE_TIME + 0.12
	_swing = 0.0
	_hit_in = -1.0
	_stagger = 0.0
	player.animator.action("dodge", DODGE_TIME + 0.08)


func draw(on: bool) -> void:
	drawn = on
	_since = 0.0
	if _sword:
		_sword.visible = on


func is_busy() -> bool:
	return _swing > 0.0 or _dodge > 0.0 or _stagger > 0.0


func is_safe() -> bool:
	return _dodge > DODGE_TIME - DODGE_SAFE


func dodge_velocity() -> Vector3:
	return _dodge_dir * DODGE_SPEED * smoothstep(0.0, 0.2, _dodge) if _dodge > 0.0 else Vector3.ZERO


func move_factor() -> float:
	return 0.3 if _swing > 0.0 or _stagger > 0.0 else 1.0


func flinch(heavy: bool) -> void:
	draw(true)
	if heavy or _swing <= 0.0:
		_swing = 0.0
		_hit_in = -1.0
		_stagger = minf(player.animator.action("hurt"), 0.55)


func reset() -> void:
	_swing = 0.0
	_dodge = 0.0
	_stagger = 0.0
	_hit_in = -1.0
	draw(false)


func _physics_process(delta: float) -> void:
	_rest -= delta
	_dodge = maxf(_dodge - delta, 0.0)
	_stagger = maxf(_stagger - delta, 0.0)
	_since += delta
	if _hit_in >= 0.0:
		_hit_in -= delta
		if _hit_in < 0.0:
			var dir := Vector3(sin(player.facing()), 0, cos(player.facing()))
			var blow := DAMAGE * strength * randf_range(0.9, 1.15)
			var hits: Array = []
			if eco and (player.mode == Player.Mode.SWIM or player.seat):
				hits = eco.player_thrust(player.global_position + Vector3(0, 1.1, 0), player.look_direction(), REACH + (2.4 if player.seat else 0.7), blow)
			elif eco:
				hits = eco.player_strike(player.global_position, dir, REACH, blow)
			swung.emit(not hits.is_empty())
	if _swing > 0.0:
		_swing -= delta
		if _swing <= 0.0:
			_swing = 0.0
			if _buffered:
				attack()
			else:
				_rest = 0.1
	elif _since > 1.4:
		_second = false
	if drawn and _since > SHEATHE_AFTER and _swing <= 0.0:
		draw(false)
