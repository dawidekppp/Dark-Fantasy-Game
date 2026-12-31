class_name CreatureBrain
extends RefCounted
## Decides what a creature does. Called a few times per second, never every frame.
## Each temper has its own routine: timid, territorial, predator (packs) and ambusher.

enum State { CALM, WARY, FLEE, WARN, HUNT, CIRCLE, FEED, RETURN, LURK }

const T := SpeciesDef.Temper

var c: Creature
var def: SpeciesDef
var state := State.CALM
var target: Node3D                 ## Player or Creature being hunted.
var hunger := randf()
var _time := 0.0                   ## Seconds in the current state.
var _task := 0.0                   ## Seconds left of the current calm activity.
var _goal := Vector3.ZERO
var _patience := 0.0
var _side := 1.0
var _walking := false


func _init(creature: Creature) -> void:
	c = creature
	def = c.def
	_side = 1.0 if randf() < 0.5 else -1.0
	_goal = c.position
	if def.temper == T.AMBUSHER:
		state = State.LURK


func _go(s: State) -> void:
	if state != s:
		state = s
		_time = 0.0


func think(dt: float) -> void:
	_time += dt
	hunger = minf(hunger + dt / 240.0, 1.0)
	if target and (not is_instance_valid(target) or (target is Creature and (target as Creature).dead and state != State.FEED) or (target is Player and (target as Player).health <= 0.0)):
		target = null
		if state in [State.HUNT, State.CIRCLE]:
			_go(State.RETURN)
	match def.temper:
		T.TIMID: _timid(dt)
		T.TERRITORIAL: _territorial(dt)
		T.PREDATOR: _predator(dt)
		T.AMBUSHER: _ambusher(dt)


func on_hurt(from: Node3D) -> void:
	var now := c.eco.now
	if def.temper == T.TIMID:
		c.herd.alarm(from.global_position, now, 12.0)
		return
	if c.health < c.def.health * c.size * def.flee_below:
		_patience = 14.0
		_go(State.FLEE)
		c.herd.alarm_from = from.global_position
		return
	target = from
	c.herd.angry_until = now + def.chase_time
	if state != State.CIRCLE:
		_go(State.HUNT)


# ---------------------------------------------------------------- shared pieces

func _flat_to(p: Vector3) -> Vector3:
	return Vector3(p.x - c.global_position.x, 0, p.z - c.global_position.z)


func _stand(stance: String) -> void:
	c.gait = &"stand"
	c.stance = stance


## Heads for a direction but looks for a way round water, cliffs and the village first.
func _steer(dir: Vector3, gait: StringName) -> void:
	c.gait = gait
	if dir.length_squared() < 0.0001:
		return
	dir = dir.normalized()
	var ahead := 3.0 + c.speed * 0.9
	for a: float in [0.0, 0.55 * _side, -0.55 * _side, 1.15 * _side, -1.15 * _side, 1.9 * _side, -1.9 * _side]:
		var d := dir.rotated(Vector3.UP, a)
		if _passable(c.global_position + d * ahead, ahead):
			c.heading = d
			return
	c.heading = -dir


func _passable(p: Vector3, dist: float) -> bool:
	var h := c.data.height_at(p.x, p.z)
	if absf(h - c.global_position.y) > dist * (1.05 if def.id == &"goat" else 0.75):
		return false
	if not def.swims and c.data.water_level_at(p.x, p.z, h) - h > def.height * 0.45 and c.depth < 0.2:
		return false
	var s := c.data.settlement
	var d := Vector2(p.x - s.x, p.z - s.z).length()
	return d > 62.0 or d > Vector2(c.global_position.x - s.x, c.global_position.z - s.z).length()


## Player distance after noise, darkness and light, or INF when there is nobody to notice.
func _player_felt() -> float:
	var p := c.eco.player
	if p == null or p.health <= 0.0 or not c.eco.player_present:
		return INF
	var d := c.global_position.distance_to(p.global_position)
	# Animals that stand their ground also see you when you hold still.
	return d / p.presence / maxf(c.eco.player_noise, 0.0 if def.temper == T.TIMID or def.id == &"hollow" else 0.85)


func _nearest(kinds: Array[StringName], within: float) -> Creature:
	var best: Creature = null
	var bd := within * within
	for o in c.eco.creatures:
		if o != c and not o.dead and o.def.id in kinds:
			var d := o.global_position.distance_squared_to(c.global_position)
			if o.gait == &"stalk":   # A stalking hunter gets twice as close before it is noticed.
				d *= 4.0
			if d < bd:
				bd = d
				best = o
	return best


## Grazing, resting and short walks around the group's home.
func _calm(dt: float, spread := 16.0) -> void:
	_task -= dt
	if _walking:
		var to := _flat_to(_goal)
		if to.length() < 1.2 + c.radius() or _task <= 0.0:
			_walking = false
			_task = randf_range(5.0, 14.0)
		else:
			_steer(to, &"walk")
			return
	if _task <= 0.0:
		var strayed := _flat_to(c.herd.home).length() > spread * 1.6
		if strayed or randf() < 0.55:
			var a := randf() * TAU
			var r := spread * sqrt(randf())
			_goal = c.herd.home + Vector3(cos(a) * r, 0, sin(a) * r)
			_walking = true
			_task = 25.0
		else:
			_task = randf_range(5.0, 14.0)
			c.stance = "graze" if randf() < 0.7 and c.has_clip("graze") else "idle"
	else:
		_stand(c.stance if c.stance in ["graze", "idle"] else "idle")


func _return(dt: float) -> void:
	var to := _flat_to(c.herd.home)
	if to.length() < 8.0 or _time > 40.0:
		_go(State.LURK if def.temper == T.AMBUSHER else State.CALM)
		return
	_steer(to, &"walk" if _time > 3.0 or def.temper != T.PREDATOR else &"run")
	_task = dt


func _flee(from: Vector3) -> void:
	var away := -_flat_to(from)
	var together := _flat_to(c.herd.centre())
	_steer(away.normalized() + together.limit_length(6.0) * 0.05 + Vector3(sin(_time * 1.7 + c.get_instance_id() % 7), 0, cos(_time * 1.3)) * 0.18, &"run")


## Runs at the target and strikes when it is in reach.
func _engage(dt: float) -> void:
	var to := _flat_to(target.global_position)
	var gap: float = to.length() - c.radius() - (target.radius() if target is Creature else 0.3)
	if gap < def.reach * c.size * 0.85:
		c.heading = to.normalized()
		if c.can_strike() and to.normalized().dot(c.forward()) > 0.8:
			c.strike(target)
		elif gap < def.reach * 0.3 and not c.is_acting():
			_stand("alert" if c.has_clip("alert") else "idle")
		else:
			_stand("idle")
		return
	_steer(to + target.get("velocity") * clampf(gap / 9.0, 0.0, 0.6) if target is CharacterBody3D else to, &"run")
	_patience -= dt


func _start_hunt(who: Node3D) -> void:
	target = who
	_patience = def.chase_time * randf_range(0.8, 1.2) * (1.6 if who is Creature else 1.0)
	_go(State.HUNT)


# ---------------------------------------------------------------- tempers

func _timid(dt: float) -> void:
	var now := c.eco.now
	var felt := _player_felt()
	var danger := _nearest(def.fears, def.alarm) if not def.fears.is_empty() else null
	if felt < def.alarm:
		c.herd.alarm(c.eco.player.global_position, now, randf_range(5.0, 8.0))
	elif danger:
		c.herd.alarm(danger.global_position, now, randf_range(4.0, 7.0))
	if now < c.herd.alarm_until:
		if state != State.FLEE and randf() < 0.3:
			c.say("warn")
		_go(State.FLEE)
		_flee(c.herd.alarm_from)
		return
	if state == State.FLEE:   # The group settles where it stopped, so a chased herd really moves on.
		c.herd.home = c.herd.home.lerp(c.herd.centre(), 0.7)
		_walking = false
		_task = 0.0
	if felt < def.alarm * 1.9:
		_go(State.WARY)
		c.heading = _flat_to(c.eco.player.global_position).normalized()
		_stand("alert" if c.has_clip("alert") else "idle")
		return
	_go(State.CALM)
	_calm(dt)


func _territorial(dt: float) -> void:
	var now := c.eco.now
	var felt := _player_felt()
	match state:
		State.FLEE:
			_patience -= dt
			_flee(c.herd.alarm_from)
			if _patience <= 0.0:
				_go(State.RETURN)
		State.WARN:
			c.heading = _flat_to(c.eco.player.global_position).normalized()
			_stand("alert" if c.has_clip("alert") else "idle")
			if felt < def.alarm * 0.62 or (felt < def.alarm and _time > 2.6):
				_start_hunt(c.eco.player)
			elif felt > def.alarm * 1.9:
				_go(State.CALM)
		State.HUNT:
			if target == null or _patience <= 0.0 or _flat_to(c.herd.home).length() > 55.0 + def.alarm * 2.0:
				target = null
				_go(State.RETURN)
			else:
				_engage(dt)
		State.RETURN:
			_return(dt)
			if felt < def.alarm * 0.5:
				_go(State.CALM)
		_:
			if now < c.herd.angry_until and c.herd.members.size() > 1 and felt < def.sight and target == null:
				_start_hunt(c.eco.player)
			elif felt < def.alarm * 1.5:
				_go(State.WARN)
				c.say("warn")
				if c.has_clip("roar"):
					c.heading = _flat_to(c.eco.player.global_position).normalized()
					c.play_once("roar")
			elif hunger > 0.75 and not def.prey.is_empty() and _nearest(def.prey, def.sight * 0.6):
				hunger = 0.2
				_start_hunt(_nearest(def.prey, def.sight * 0.6))
			else:
				_go(State.CALM)
				_calm(dt)


func _predator(dt: float) -> void:
	var now := c.eco.now
	var felt := _player_felt()
	var pack := c.herd.alive()
	var bold := pack >= 2 and (c.eco.night or hunger > 0.6 or pack >= 4)
	match state:
		State.FLEE:
			_patience -= dt
			_flee(c.herd.alarm_from)
			if _patience <= 0.0:
				_go(State.RETURN)
		State.HUNT:
			if target == null or _patience <= 0.0:
				target = null
				_go(State.RETURN)
				return
			if target is Player and not c.herd.take_turn(c, now, 5.0):
				_go(State.CIRCLE)
				return
			if target is Creature and (target as Creature).gait != &"run" and _flat_to(target.global_position).length() > 11.0:
				_steer(_flat_to(target.global_position), &"walk" if _flat_to(target.global_position).length() > def.sight * 0.6 else &"stalk")
				return
			_engage(dt)
			if target is Creature and (target as Creature).dead:
				_go(State.FEED)
		State.CIRCLE:
			_circle(dt, now, pack)
		State.FEED:
			hunger = maxf(hunger - dt / 12.0, 0.0)
			if target == null or not is_instance_valid(target) or _time > 18.0 or felt < 9.0:
				target = null
				_go(State.CALM)
			elif _flat_to(target.global_position).length() > 1.3 + target.get("def").radius:
				_steer(_flat_to(target.global_position), &"walk")
			else:
				c.heading = _flat_to(target.global_position).normalized()
				_stand("graze")
		State.RETURN:
			_return(dt)
			if felt < def.alarm * 0.6 and _time > 4.0:
				_go(State.CALM)
		_:
			var foe := _nearest(def.fears, 16.0)
			if foe:
				_patience = 6.0
				c.herd.alarm_from = foe.global_position
				_go(State.FLEE)
			elif felt < def.alarm * (1.25 if c.eco.night else 0.9):
				if bold:
					target = c.eco.player
					c.say("warn")
					for m in c.herd.members:
						if is_instance_valid(m) and not m.dead and m.brain.target == null:
							m.brain.target = target
							m.brain._go(State.CIRCLE)
				elif felt < def.alarm * 0.55:
					_patience = 5.0
					c.herd.alarm_from = c.eco.player.global_position
					_go(State.FLEE)
				else:
					c.heading = _flat_to(c.eco.player.global_position).normalized()
					_stand("alert")
			elif hunger > 0.45:
				var meal := _nearest(def.prey, def.sight)
				if meal:
					_start_hunt(meal)
				else:
					_calm(dt, 30.0)
			else:
				if c.eco.night and randf() < dt / 70.0 and c.has_clip("howl") and not c.is_acting():
					c.play_once("howl")
					c.say("howl", 6.0)
				_calm(dt, 24.0)


## The pack keeps moving around its victim. One wolf at a time darts in; light keeps them further out.
func _circle(dt: float, now: float, pack: int) -> void:
	if target == null:
		_go(State.RETURN)
		return
	var to := _flat_to(target.global_position)
	var dist := to.length()
	if dist > def.sight * 1.1 or _time > 45.0 or (pack < 2 and c.health < c.def.health * 0.6):
		target = null
		_go(State.RETURN)
		return
	var ring := 8.5 + (6.0 if c.eco.player_lit else 0.0) + (c.get_instance_id() % 3)
	var tangent := to.normalized().rotated(Vector3.UP, PI * 0.5 * _side)
	_steer(tangent + to.normalized() * clampf((dist - ring) * 0.25, -1.0, 1.0), &"run" if dist > ring * 1.7 else &"stalk")
	if randf() < dt * 0.2:
		_side = -_side
	if _time > (2.0 if not c.eco.player_lit else 4.5) and randf() < dt * 0.8 and c.herd.take_turn(c, now, 5.0):
		_patience = 5.0
		_go(State.HUNT)


func _ambusher(dt: float) -> void:
	var felt := _player_felt()
	match state:
		State.FLEE:
			_patience -= dt
			_flee(c.herd.alarm_from)
			if _patience <= 0.0:
				_go(State.RETURN)
		State.HUNT:
			if target == null or _patience <= 0.0:
				target = null
				_go(State.RETURN)
			else:
				_engage(dt)
				if def.id == &"fenmaw" and c.depth < -2.5:   # Does not follow far onto dry ground.
					_patience -= dt * 2.0
		State.RETURN:
			_return(dt)
		_:
			if felt < def.alarm:
				c.heading = _flat_to(c.eco.player.global_position).normalized()
				c.say("warn", 4.0)
				if c.has_clip("roar"):
					c.play_once("roar")
				_start_hunt(c.eco.player)
			elif def.id == &"hollow":
				_follow_unseen(dt, felt)
			else:
				var meal := _nearest(def.prey, def.alarm)
				if meal:
					_start_hunt(meal)
				else:
					_stand("hide")


## The Hollow trails the player through the trees and stands like a dead trunk while it is being looked at.
func _follow_unseen(dt: float, felt: float) -> void:
	var d := _flat_to(c.eco.player.global_position)
	if felt == INF or d.length() > def.sight * 1.6:
		_stand("hide")
		return
	if c.eco.player_looks_at(c.global_position + Vector3.UP * 1.6):
		_patience += dt
		_stand("hide")
		if _patience > 9.0:
			_patience = 0.0
			c.play_once("roar")
			c.say("warn", 6.0)
			_start_hunt(c.eco.player)
		return
	_patience = maxf(_patience - dt * 0.2, 0.0)
	_steer(d, &"stalk")
