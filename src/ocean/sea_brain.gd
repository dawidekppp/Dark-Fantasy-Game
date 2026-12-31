class_name SeaBrain
extends CreatureBrain
## Behaviour of ordinary sea animals. Roles come from data/ocean/life.json:
## playful (seal), glider (ray), shark, lurker (eel), giant (whale).

var s: SeaCreature
var role := ""
var _band := Vector2(-20, -2)      ## Heights it likes to swim at.
var _wander := randf() * TAU
var _phase := randf() * 100.0
var _breath := randf_range(10.0, 70.0)
var _wait := 0.0


func _init(creature: Creature) -> void:
	super(creature)
	s = creature as SeaCreature
	var h: Dictionary = SeaLife.habitat(def.id)
	role = h.get("role", "glider")
	var b: Array = h.get("swims", [2, 12])
	_band = Vector2(-float(b[1]), -float(b[0]))
	state = State.CALM


func think(dt: float) -> void:
	_time += dt
	_phase += dt
	_wait -= dt
	hunger = minf(hunger + dt / 200.0, 1.0)
	if target and (not is_instance_valid(target) or (target is Creature and (target as Creature).dead and state != State.FEED) or (target is Player and not _reachable(target))):
		target = null
		if state in [State.HUNT, State.CIRCLE]:
			_go(State.RETURN)
	match role:
		"playful": _playful(dt)
		"shark": _shark(dt)
		"lurker": _lurker(dt)
		"giant": _giant(dt)
		_: _glider(dt)


func on_hurt(from: Node3D) -> void:
	if role in ["playful", "giant"] or s.health < def.health * s.size * def.flee_below:
		_patience = 16.0
		c.herd.alarm(from.global_position, c.eco.now, 12.0)
		_go(State.FLEE)
		return
	target = from
	_patience = def.chase_time
	_go(State.HUNT)


# ---------------------------------------------------------------- shared pieces

## In the water, and deep enough to follow.
func _reachable(who: Node3D) -> bool:
	if who is Creature:
		return true
	var p := who as Player
	if p == null or p.health <= 0.0 or not c.eco.player_present:
		return false
	return p.seat is Boat or p.water_level - p.global_position.y > 1.2 and not SeaAir.inside(p.global_position)


## Distance to the player as the animal feels it: thrashing carries far, drifting hardly.
func _felt() -> float:
	var p := c.eco.player
	if not _reachable(p):
		return INF
	return s.global_position.distance_to(p.global_position) / clampf(0.65 + p.velocity.length() * 0.13, 0.65, 1.2)


func _swim(dir: Vector3, speed: float) -> void:
	var d := dir.normalized() if dir.length_squared() > 0.0001 else s.forward3()
	if s.lod.level == CreatureLod.Level.NEAR and speed > 0.5:   # Look out for rocks and hulls.
		var ahead := 2.5 + s.length * 0.6 + s.speed * 0.6
		var space := s.get_world_3d().direct_space_state
		for a: float in [0.0, 0.7 * _side, -0.7 * _side, 1.4 * _side]:
			var e := d.rotated(Vector3.UP, a)
			var q := PhysicsRayQueryParameters3D.create(s.global_position, s.global_position + e * ahead, 1)
			if space.intersect_ray(q).is_empty():
				d = e
				break
			if a == 1.4 * _side:
				d = (d + Vector3.UP * 1.5).normalized()
	s.aim = d
	s.pace = speed


func _cruise(dt: float, speed: float, spread: float) -> void:
	_wander += (randf() - 0.5) * dt * 1.6 + sin(_phase * 0.21) * dt * 0.22
	var dir := Vector3(sin(_wander), 0, cos(_wander))
	var home := c.herd.home - s.global_position
	home.y = 0.0
	if home.length() > spread:
		dir = dir.lerp(home.normalized(), 0.75)
		_wander = atan2(dir.x, dir.z)
	var pal := c.herd.centre() - s.global_position
	if c.herd.members.size() > 1 and pal.length() > 5.0 + s.length * 2.0:
		dir += pal.normalized() * 0.5
	var floor_y := c.data.height_at(s.global_position.x, s.global_position.z)
	var want := lerpf(maxf(_band.x, floor_y + 1.0 + s.length * 0.2), _band.y, 0.5 + 0.5 * sin(_phase * 0.13 + c.get_instance_id() % 7))
	dir.y = clampf((want - s.global_position.y) * 0.12, -0.45, 0.45)
	_swim(dir, speed)


func _run(dt: float) -> bool:
	_patience -= dt
	if _patience <= 0.0:
		_go(State.CALM)
		c.herd.home = s.global_position
		return false
	var away := s.global_position - c.herd.alarm_from
	away.y = clampf(away.y - 2.0, -6.0, 1.0) if s.global_position.y > c.data.height_at(s.global_position.x, s.global_position.z) + 4.0 else 1.0
	_swim(away.normalized() + Vector3(sin(_phase * 1.9), 0, cos(_phase * 1.6)) * 0.25, s.sprint())
	return true


func _attack(dt: float) -> void:
	_patience -= dt
	var at := target.global_position + (Vector3(0, 0.2 if (target as Player).seat else 0.9, 0) if target is Player else Vector3.ZERO)
	var to := at - s.mouth()
	var gap := to.length() - (0.4 if target is Player else (target as Creature).girth())
	if gap < def.reach * s.size + s.speed * 0.25 and s.can_strike() and to.normalized().dot(s.forward3()) > 0.35:
		s.strike(target)
	_swim(at - s.global_position, s.sprint() * (0.8 if s.is_acting() else 1.0))


# ---------------------------------------------------------------- roles

## Seals come to look, circle the diver and dart off again. They vanish when something hunts.
func _playful(dt: float) -> void:
	var danger := _nearest(def.fears, def.sight)
	if danger:
		c.herd.alarm(danger.global_position, c.eco.now, 8.0)
		_patience = maxf(_patience, 7.0)
		_go(State.FLEE)
	if state == State.FLEE:
		_run(dt)
		return
	_breath -= dt
	if _breath < 0.0:   # Up for air.
		s.breach = true
		_swim(Vector3(s.forward().x, 0.9, s.forward().z), s.cruise() * 1.4)
		if s.global_position.y > -0.7 or _breath < -14.0:
			_breath = randf_range(35.0, 70.0)
			s.breach = false
		return
	var felt := _felt()
	if felt < def.sight and _wait < 0.0:
		var p := c.eco.player.global_position + Vector3(0, 0.8, 0)
		var to := p - s.global_position
		var ring := 3.2 + 1.4 * sin(_phase * 0.6)
		var round := to.normalized().rotated(Vector3.UP, PI * 0.5 * _side)
		_swim(round + to.normalized() * clampf((to.length() - ring) * 0.35, -1.0, 1.0) + Vector3(0, sin(_phase * 1.3) * 0.35, 0), s.cruise() * (1.9 if to.length() > 7.0 else 1.3))
		if _time > 26.0:
			_wait = randf_range(15.0, 40.0)
			_time = 0.0
		return
	if felt == INF or felt > def.sight:
		_time = 0.0
	_cruise(dt, s.cruise(), 45.0)


func _glider(dt: float) -> void:
	if state == State.HUNT and target:   # Stings once, then leaves.
		_attack(dt)
		if _patience <= 0.0 or not s.can_strike() and _time > 1.5:
			_patience = 10.0
			c.herd.alarm_from = target.global_position
			target = null
			_go(State.FLEE)
		return
	if state == State.FLEE:
		_run(dt)
		return
	if _felt() < def.alarm * 0.5:
		_patience = 5.0
		c.herd.alarm_from = c.eco.player.global_position
		_go(State.FLEE)
		return
	_cruise(dt, s.cruise(), 60.0)


## Sharks look before they bite: first a wide circle, which narrows. Standing in the shallows or a ship's cabin ends it.
func _shark(dt: float) -> void:
	var felt := _felt()
	match state:
		State.FLEE:
			_run(dt)
		State.CIRCLE:
			if target == null:
				_go(State.RETURN)
				return
			var to := target.global_position + Vector3(0, 0.6, 0) - s.global_position
			var ring := lerpf(14.0, 6.5, clampf(_time / 13.0, 0.0, 1.0))
			_swim(to.normalized().rotated(Vector3.UP, PI * 0.5 * _side) + to.normalized() * clampf((to.length() - ring) * 0.2, -1.0, 1.0), s.cruise() * (1.9 if to.length() > ring * 1.8 else 1.25))
			s.breach = target is Player and target.global_position.y > -2.2   # The fin shows first.
			if to.length() > def.sight * 1.5:
				target = null
			elif _time > 13.0 and (s.health > def.health * 0.5) and c.herd.take_turn(c, c.eco.now, 6.0):
				if (target as Player).seat is Boat:   # A boat is not worth breaking teeth on.
					target = null
					_wait = 30.0
					return
				_patience = 6.0
				s.say("warn")
				_go(State.HUNT)
		State.HUNT:
			if target == null:
				_go(State.RETURN)
				return
			_attack(dt)
			if s.can_strike() == false and _time > 0.8 and not s.is_acting() or _patience <= 0.0:
				_side = -_side
				if target is Player:   # One bite, then out again: a chance to climb out.
					_patience = 3.0
					c.herd.alarm_from = target.global_position
					_go(State.CIRCLE)
					_time = 5.0
				elif _patience <= 0.0:
					target = null
					hunger = 0.3
		State.RETURN:
			_wait = maxf(_wait, 8.0)
			_go(State.CALM)
		_:
			s.breach = false
			var foe := _nearest(def.fears, 60.0)
			if foe:
				_patience = 12.0
				c.herd.alarm_from = foe.global_position
				_go(State.FLEE)
			elif felt < def.alarm and _wait < 0.0:
				target = c.eco.player
				s.say("warn", -4.0)
				_go(State.CIRCLE)
			elif hunger > 0.7 and _nearest(def.prey, def.sight):
				target = _nearest(def.prey, def.sight)
				_patience = 14.0
				_go(State.HUNT)
			else:
				_cruise(dt, s.cruise(), 80.0)


## Eels keep to a hole. They gape first; whoever stays gets bitten, whoever leaves is left alone.
func _lurker(dt: float) -> void:
	var felt := _felt()
	var home := c.herd.home + Vector3(0, 0.7, 0)
	match state:
		State.FLEE:
			_run(dt)
		State.HUNT:
			if target == null or _patience <= 0.0 or s.global_position.distance_to(home) > 15.0:
				target = null
				_go(State.RETURN)
			else:
				_attack(dt)
		State.WARN:
			s.aim = c.eco.player.global_position + Vector3(0, 1, 0) - s.global_position
			s.pace = 0.0
			if felt > def.alarm * 1.5:
				_go(State.CALM)
			elif felt < def.alarm * 0.55 or _time > 3.2:
				target = c.eco.player
				_patience = def.chase_time
				_go(State.HUNT)
		State.RETURN:
			var to := home - s.global_position
			_swim(to, s.cruise() * 1.3)
			if to.length() < 1.5 or _time > 14.0:
				_wait = 5.0
				_go(State.CALM)
		_:
			if felt < def.alarm and _wait < 0.0:
				s.say("warn")
				_go(State.WARN)
			else:
				var a := _phase * 0.25
				_swim(home + Vector3(cos(a), 0.15 * sin(a * 2.0), sin(a)) * 2.4 - s.global_position, s.cruise() * 0.5)


## Whales travel. Every minute or so they come up to blow. They ignore people and leave when something is wrong.
func _giant(dt: float) -> void:
	if state == State.FLEE:
		_run(dt)
		return
	var hunter := _nearest(def.fears, 170.0)
	if hunter:
		_patience = 25.0
		c.herd.alarm_from = hunter.global_position
		_go(State.FLEE)
		return
	_breath -= dt
	if _breath < 0.0:
		s.breach = true
		_swim(Vector3(s.forward().x, clampf(-s.global_position.y * 0.06, 0.06, 0.35), s.forward().z), s.cruise() * 1.2)
		if s.global_position.y > -s.back * 1.0 - 0.4 and _wait < 0.0:
			_wait = 6.0
			SeaFx.spout(s.get_parent(), Vector3(s.mouth().x, 0.3, s.mouth().z))
			s.say("blow", 2.0)
		if _breath < -24.0:
			_breath = randf_range(45.0, 80.0)
			s.breach = false
		return
	_cruise(dt, s.cruise(), 260.0)
