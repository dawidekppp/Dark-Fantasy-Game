class_name GiantBrain
extends CreatureBrain
## What a giant wants. Every kind lives its own day on a long round of places: it walks, feeds, stands listening, sleeps.
## People disturb that day in different ways: the Elderhorn hardly cares, the Fenstrider leaves, the Cragback defends its
## valley, the Rimefang hunts, the Shepherd watches back and the Cinderwyrm follows sounds. Each blow is announced.

enum Mood { ROAM, REST, SLEEP, WATCH, WARN, CHARGE, LEAVE, HUNT, STALK, FEED, SEEK, UNDER, UP, STILL }

var g: Giant
var mood := Mood.ROAM
var leg := 0                        ## Waypoint it walks to.
var crowd := 0.0                    ## Seconds somebody stood too close.
var calm_until := 0.0               ## No new quarrel before this moment.
var watched := 0.0                  ## Seconds the Shepherd was watched in peace.
var heard := Vector3.INF            ## Last place where the wyrm heard feet.
var blows := 0
var provoked := false               ## Somebody hurt it: no warning is enough any more.
var _rest_for := 0.0
var _clip := "idle"
var _woken := false
var _once_done := false


func _init(creature: Creature) -> void:
	super(creature)
	g = creature as Giant
	state = State.CALM
	hunger = randf_range(0.2, 0.7)
	leg = int(g.plan.get("leg", 0))
	calm_until = 0.0
	if g.is_worm():
		_mood(Mood.UNDER)


func at_ease() -> bool:
	return mood in [Mood.ROAM, Mood.REST, Mood.UP, Mood.WATCH]


func _mood(m: Mood) -> void:
	if mood != m:
		mood = m
		_time = 0.0
		_once_done = false


func think(dt: float) -> void:
	_time += dt
	hunger = minf(hunger + dt / 420.0, 1.0)
	c.health = minf(c.health + dt * def.health * 0.0007, def.health)
	if target and (not is_instance_valid(target) or target is Creature and (target as Creature).dead or target is Player and (target as Player).health <= 0.0):
		target = null
	match def.id:
		&"cinderwyrm": _wyrm(dt)
		_: _walker(dt)


func on_hurt(from: Node3D) -> void:
	g.lying = false
	if c.health < def.health * def.flee_below and not g.plan.get("yielded", false):
		_yield(from)
		return
	if g.plan.get("yielded", false) and mood == Mood.LEAVE:
		return
	target = from
	provoked = true
	_patience = def.chase_time
	if g.is_worm():
		heard = from.global_position
		return
	if mood in [Mood.CHARGE, Mood.HUNT]:
		return
	if mood == Mood.SLEEP:
		c.play_once("wake")
	_mood(Mood.WARN)


## Badly hurt it has had enough: it loses some of what the hunter came for and walks away. Following it is a choice.
func _yield(from: Node3D) -> void:
	g.plan.yielded = true
	var pile := {}
	var n := 0
	for id: StringName in def.drops:
		if n < 2 or id == def.drops.keys()[-1]:
			pile[String(id)] = maxi(int((def.drops[id] as Vector3).x / 2.0), 1)
		n += 1
	var side := c.global_position.lerp(from.global_position, 0.6)
	side.y = c.data.height_at(side.x, side.z)
	g.drop(pile, side)
	c.eco.giants.tell("%s has had enough. It left something behind." % def.title)
	c.play_once("roar")
	c.say("hurt", 4.0)
	target = null
	_away_from(from.global_position)


func _away_from(p: Vector3) -> void:
	var far := 0.0
	for i in g.route.size():
		var d := g.route[i].distance_to(p)
		if d > far:
			far = d
			leg = i
	_patience = 45.0
	if g.is_worm():
		_mood(Mood.UP)
		_time = 100.0
	else:
		_mood(Mood.LEAVE)


# ---------------------------------------------------------------- the four-legged ones and the Shepherd

func _walker(dt: float) -> void:
	var p := c.eco.player
	var felt := _player_felt()
	g.lying = mood == Mood.SLEEP
	match mood:
		Mood.ROAM: _roam(dt)
		Mood.REST: _rest_here(dt)
		Mood.SLEEP: _sleep(dt)
		Mood.STILL: _still()
		Mood.LEAVE:
			_steer(_flat_to(g.route[leg]), &"run" if _patience > 25.0 and def.id != &"shepherd" else &"walk")
			_patience -= dt
			if _patience <= 0.0 or _flat_to(g.route[leg]).length() < 16.0:
				calm_until = c.eco.now + 30.0
				_mood(Mood.ROAM)
			elif def.id == &"fenstrider" and felt < 20.0 and c.can_strike() and _flat_to(p.global_position).normalized().dot(c.forward()) > -0.2:
				c.strike(p)   # Cornered.
		Mood.WATCH: _watch(dt, felt)
		Mood.WARN: _warn(felt)
		Mood.CHARGE: _charge(dt)
		Mood.STALK: _stalk(dt, felt)
		Mood.HUNT: _hunt(dt)
		Mood.FEED:
			hunger = maxf(hunger - dt / 20.0, 0.0)
			_stand("graze")
			if _time > 24.0 or felt < 30.0:
				_mood(Mood.ROAM)
	if mood in [Mood.ROAM, Mood.REST, Mood.STILL]:
		_notice(felt)


## Walks the round. What it does at the next stop depends on its kind and the hour.
func _roam(_dt: float) -> void:
	if _sleepy() and leg == 0 and _flat_to(g.route[0]).length() < 14.0:
		_mood(Mood.SLEEP)
		return
	if def.id == &"shepherd" and not c.eco.night:
		_mood(Mood.STILL)
		return
	var to := _flat_to(g.route[leg])
	if to.length() < 14.0:
		leg = (leg + 1) % g.route.size()
		g.plan.leg = leg
		var ways: Array = g.info.rests
		_clip = ways[randi() % ways.size()]
		_rest_for = randf_range(18.0, 50.0) * (1.6 if _clip == "graze" else 1.0)
		_mood(Mood.REST)
		return
	if def.id == &"rimefang" and hunger > 0.45:
		var meal := _nearest(def.prey, def.sight)
		if meal:
			target = meal
			_mood(Mood.STALK)
			return
	_steer(to, &"walk")


func _rest_here(_dt: float) -> void:
	_stand(_clip)
	if _time > _rest_for:
		_mood(Mood.ROAM)


func _sleepy() -> bool:
	match g.info.sleeps:
		"night": return c.eco.night
		"day": return not c.eco.night and int(c.eco.env.hour) % 6 < 4
		"often": return int(c.eco.env.hour) % 6 < 3
	return false


func _sleep(_dt: float) -> void:
	_stand("sleep")
	if _time < 4.0:
		return
	var near := _player_felt()
	var wakes := near < (24.0 if def.id == &"elderhorn" else 30.0)
	if wakes or not _sleepy() and _time > 40.0:
		g.lying = false
		c.play_once("wake")
		c.say("warn" if wakes else "call", 0.0)
		_mood(Mood.WATCH if wakes else Mood.ROAM)


## By day the Shepherd is one more dead tree.
func _still() -> void:
	_stand("idle")
	if c.eco.night:
		_mood(Mood.ROAM)
		c.say("call", 4.0)


## Decides whether somebody is worth leaving the daily round for.
func _notice(felt: float) -> void:
	var now := c.eco.now
	if felt == INF or now < calm_until:
		return
	match def.id:
		&"elderhorn":
			if felt < 42.0:
				_mood(Mood.WATCH)
		&"fenstrider":
			if felt < def.alarm:
				c.say("warn", 2.0)
				_away_from(c.eco.player.global_position)
				_patience = 30.0
		&"cragback":
			if felt < def.alarm:
				_mood(Mood.WATCH)
		&"rimefang":
			if felt < def.alarm * (0.6 if c.eco.player_lit else 1.0) * (1.25 if c.eco.night else 1.0):
				target = c.eco.player
				_mood(Mood.STALK if hunger > 0.35 else Mood.WATCH)
		&"shepherd":
			if felt < 75.0:
				_mood(Mood.WATCH)


func _watch(dt: float, felt: float) -> void:
	var p := c.eco.player
	c.heading = _flat_to(p.global_position).normalized()
	_stand("alert")
	var close := _flat_to(p.global_position).length()
	match def.id:
		&"elderhorn":
			crowd = maxf(crowd + (dt if close < def.alarm else -dt), 0.0)
			if crowd > 3.0:
				crowd = 0.0
				target = p
				_mood(Mood.WARN)
			elif _time > 11.0 or felt > 70.0:   # It has seen enough and goes on with its day.
				calm_until = c.eco.now + (25.0 if close > def.alarm * 1.4 else 3.0)
				_mood(Mood.ROAM)
		&"cragback":
			if felt < def.alarm * 0.55 or felt < def.alarm and _time > 7.0:
				target = p
				_mood(Mood.WARN)
			elif felt > def.alarm * 1.25 and _time > 5.0:
				_mood(Mood.ROAM)
		&"shepherd": _watched(dt, felt, close)
		_:
			if felt < 28.0:
				target = p
				_mood(Mood.WARN)
			elif _time > 9.0:
				calm_until = c.eco.now + 25.0
				_mood(Mood.ROAM)


## Somebody who only looks is looked at. Twenty quiet seconds are answered with a gift, once.
func _watched(dt: float, felt: float, close: float) -> void:
	var quiet := c.eco.player_noise < 1.05 and close > 12.0
	if quiet and c.eco.player_looks_at(c.global_position + Vector3.UP * def.height * 0.6, 200.0):
		watched += dt
	if watched > 20.0 and not g.plan.get("gift", false):
		g.plan.gift = true
		_stand("graze")
		var at := c.global_position + c.forward() * 7.0
		at.y = c.data.height_at(at.x, at.z)
		g.drop({"pale_tine": 1}, at)
		c.say("call", 4.0)
		c.eco.giants.tell("It bows its head. When it lifts it again, something pale lies on the ground.")
		_away_from(c.eco.player.global_position)
		_patience = 24.0
		return
	crowd = maxf(crowd + (dt if close < def.alarm else -dt), 0.0)
	if crowd > 5.0:
		crowd = 0.0
		target = c.eco.player
		_mood(Mood.WARN)
	elif felt > 110.0 or _time > 45.0:
		calm_until = c.eco.now + 25.0
		_mood(Mood.ROAM)


## Faces the one it means, rears and roars. Leaving now ends the matter.
func _warn(felt: float) -> void:
	var p: Node3D = target if target else c.eco.player as Node3D
	var to := _flat_to(p.global_position)
	c.heading = to.normalized()
	_stand("alert")
	if not _once_done and (to.normalized().dot(c.forward()) > 0.75 or _time > 6.0) and not c.is_acting():
		_once_done = true
		_time = 0.0
		c.play_once("roar")
		c.say("warn", 8.0)
		c.eco.giants.roared(g)
	elif _once_done and not c.is_acting() and _time > 1.0:
		var limit := def.alarm * (0.95 if def.id == &"cragback" else 1.5)
		if felt > limit and not provoked:
			calm_until = c.eco.now + 15.0
			target = null
			_mood(Mood.ROAM)
		else:
			target = p
			_patience = def.chase_time
			blows = 0
			_mood(Mood.CHARGE)


func _charge(dt: float) -> void:
	_patience -= dt
	var gone := target == null or _patience <= 0.0 or not c.eco.player_present
	if not gone:
		var to := _flat_to(target.global_position)
		var leash := 190.0 if def.id == &"cragback" else 130.0
		gone = to.length() > 85.0 or _flat_to(g.route[0]).length() > leash + 150.0
		if not gone:
			_attack(to)
			if blows >= (4 if provoked else 2) and def.id != &"cragback":
				gone = not c.is_acting()
	if gone and not c.is_acting():
		target = null
		provoked = false
		calm_until = c.eco.now + 35.0
		c.say("call", 0.0)
		_mood(Mood.ROAM)


## Closes in and strikes at the place where the target will be. Too near to reach, it treads on the spot instead.
func _attack(to: Vector3) -> void:
	c.heading = to.normalized()
	var gap := to.length() - def.radius
	if c.is_acting():
		c.gait = &"stand"
	elif gap < def.reach * 0.85:
		if c.can_strike() and to.normalized().dot(c.forward()) > 0.55:
			blows += 1
			c.strike(target)
		else:
			c.gait = &"stand"
			c.stance = "alert"
	else:
		_steer(to, &"run")


## Low and slow until it is near enough to be seen, then the roar that gives its prey a chance.
func _stalk(dt: float, felt: float) -> void:
	if target == null:
		_mood(Mood.ROAM)
		return
	var to := _flat_to(target.global_position)
	if to.length() > def.sight * 1.5 or _time > 70.0:
		target = null
		calm_until = c.eco.now + 20.0
		_mood(Mood.ROAM)
		return
	if target is Player:
		var keep := 74.0 if c.eco.player_lit and c.eco.night else 0.0
		if to.length() < keep:   # The light holds it off. It circles and waits.
			_steer(to.rotated(Vector3.UP, PI * 0.55 * _side), &"stalk")
			return
		if to.length() < 58.0 or felt < 40.0 or c.eco.player_looks_at(c.global_position + Vector3.UP * 7.0, 110.0) and _time > 6.0 and to.length() < 90.0:
			_mood(Mood.WARN)
			return
		_steer(to, &"stalk" if to.length() < 100.0 else &"walk")
	else:
		if to.length() < 40.0:
			_patience = 14.0
			_mood(Mood.HUNT)
			return
		_steer(to, &"stalk" if to.length() < 90.0 else &"walk")
	hunger = maxf(hunger - dt * 0.0005, 0.0)


## After animals. They are quicker on their feet, so it often fails.
func _hunt(dt: float) -> void:
	_patience -= dt
	if target == null:
		_mood(Mood.FEED if blows > 0 else Mood.ROAM)
		blows = 0
		return
	if _patience <= 0.0 and not c.is_acting():
		target = null
		blows = 0
		hunger = 0.3
		_mood(Mood.ROAM)
		return
	_attack(_flat_to(target.global_position))


# ---------------------------------------------------------------- the Cinderwyrm

## Under the ground it moves along its round, or towards the last steps it heard. It sees nothing: standing still or creeping
## saves you. Where it comes up, the earth jumps for almost two seconds first.
func _wyrm(dt: float) -> void:
	var p := c.eco.player
	var d := _flat_to(p.global_position).length() if p and c.eco.player_present and p.health > 0.0 else INF
	var loud := d < def.alarm * clampf((c.eco.player_noise - 0.5) * 1.5, 0.0, 1.2)
	match mood:
		Mood.UNDER:
			if not g.buried and _time > 0.1:
				g.bury(true)
			if loud and c.eco.now > calm_until:
				heard = p.global_position
				_mood(Mood.SEEK)
				return
			var to := _flat_to(g.route[leg])
			if to.length() < 8.0:
				leg = (leg + 1) % g.route.size()
				g.plan.leg = leg
				if randf() < 0.55 and d > 60.0:   # Comes up to lie in the ash for a while.
					_surface(false)
					return
			_steer(to, &"walk")
			_furrow(dt, 0.8)
		Mood.SEEK:
			if loud:
				heard = p.global_position
			var to := _flat_to(heard)
			_furrow(dt, 1.4)
			if to.length() < 3.5 or _time > 40.0:
				if to.length() < 14.0 and blows < 3:
					blows += 1
					_mood(Mood.WARN)
					c.eco.giants.rumbled(g)
				else:
					heard = Vector3.INF
					blows = 0
					calm_until = c.eco.now + 40.0
					_mood(Mood.UNDER)
				return
			c.heading = to.normalized()
			c.gait = &"run"
		Mood.WARN:
			_stand("hide")
			if loud and _time < 0.7:   # Until now it can still follow a running step.
				heard = p.global_position
				g.global_position += (_flat_to(heard)).limit_length(4.0 * dt)
			if fmod(_time, 0.3) < dt:
				g.puff(c.global_position, 0.9 + _time)
				c.eco.heavy_step.emit(c.global_position, 0.7 + _time * 0.5)
			if _time > 1.9:
				_surface(true)
		Mood.UP:
			if c.is_acting():
				return
			c.gait = &"stand"
			if target and _time < 60.0 and d < def.radius + def.reach and (c.eco.player_noise > 0.62 or d < 7.0):
				c.heading = _flat_to(p.global_position).normalized()
				if c.can_strike() and c.heading.dot(c.forward()) > 0.7:
					c.strike(p)
					return
			_stand("alert" if target else "idle")
			if _time > (17.0 if target else _rest_for) and c.can_strike():
				_dive()


func _surface(angry: bool) -> void:
	g.bury(false)
	c.play_once("rise")
	_rest_for = randf_range(25.0, 60.0)
	target = c.eco.player if angry else null
	_patience = 17.0
	_mood(Mood.UP)
	g.puff(c.global_position, 3.2)
	c.eco.heavy_step.emit(c.global_position, 2.4)
	g.struck_ground.emit(c.global_position, 5.0)
	c._cooldown = 6.0   # Time to get up and away before it strikes again.
	if angry:
		c.say("attack", 8.0)
		g.blow(c.global_position, def.damage)
	else:
		c.say("call", 3.0)


func _dive() -> void:
	c.play_once("dive")
	c.say("warn", 0.0)
	g.puff(c.global_position, 2.6)
	target = null
	var wait := 2.7
	c.get_tree().create_timer(wait, false).timeout.connect(func() -> void:
		if is_instance_valid(g) and not g.dead:
			g.bury(true)
			g.puff(g.global_position, 2.0))
	_mood(Mood.UNDER)
	_time = -wait
	heard = Vector3.INF
	calm_until = c.eco.now + 8.0


## Dust runs along above it.
func _furrow(dt: float, strength: float) -> void:
	_task -= dt
	if _task <= 0.0 and g.buried:
		_task = 0.35
		g.puff(c.global_position, strength)
		if c.eco.focus.distance_to(c.global_position) < 200.0 and randf() < 0.45:
			c.eco.heavy_step.emit(c.global_position, 0.65)


# ---------------------------------------------------------------- finding a way

## Trees do not stop it. Deep water, cliffs, buildings and the camp do.
func _passable(p: Vector3, dist: float) -> bool:
	if target == null and def.id != &"rimefang" and c.eco.player_present:   # On its way it walks round people, not over them.
		var who := c.eco.player.global_position
		var now := _flat_to(who).length()
		if now < dist + 14.0 and Vector2(p.x - who.x, p.z - who.z).length() < minf(def.radius + 9.0, now + 1.0):
			return false
	return Giants.can_walk(c.data, def, c.global_position, p)


func _steer(dir: Vector3, gait: StringName) -> void:
	c.gait = gait
	if dir.length_squared() < 0.01:
		return
	dir = dir.normalized()
	var ahead := 10.0 + def.radius * 2.0
	for a: float in [0.0, 0.45 * _side, -0.45 * _side, 0.95 * _side, -0.95 * _side, 1.6 * _side, -1.6 * _side]:
		var d := dir.rotated(Vector3.UP, a)
		if _passable(c.global_position + d * ahead, ahead):
			c.heading = d
			return
	c.heading = dir
	if mood in [Mood.CHARGE, Mood.STALK, Mood.HUNT]:
		_patience -= 1.0   # No way through: it loses interest quickly.
