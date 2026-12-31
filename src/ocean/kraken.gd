class_name Kraken
extends SeaCreature
## The body hangs in the dark under the boat, eight arms do the rest. The sea boils and turns black before anything shows.
## It is curious first: whoever holds still while the arms look them over is let go. Whoever strikes or flees has a fight.
## Arms lean back before they fall and lie on the water for a moment afterwards. Three lost arms and it has had enough.

enum Mood { OMEN, RISE, LOOK, FIGHT, LEAVE }

const REACH_DOWN := 15.0           ## Depth of the body under the player.

var ocean: Ocean
var mood := Mood.OMEN
var clock := 0.0
var arms: Array[Tentacle] = []
var lost := 0
var still := 0.0                   ## Seconds the player has kept calm.
var spared := false
var _boil: GPUParticles3D
var _next := 3.0
var _busy: Tentacle
var _held: Tentacle                ## The arm that has got the player.
var _grip := 0.0
var _calm := 0.0
var _froth := 0.0
var _spot := Vector3.ZERO
var _ready_arms := false


func _make_brain() -> CreatureBrain:
	return LegendBrain.new(self)


func rouse(o: Ocean) -> void:
	ocean = o
	frozen = true
	eco.thrust.connect(_on_thrust)
	for i in 8:
		var a := (i + 0.5) * TAU / 8.0
		var t := Tentacle.new()
		add_child(t)
		t.out = Vector3(cos(a), 0, sin(a))
		t.start(global_position + t.out * 1.7 + Vector3(0, 2.0, 0))
		arms.append(t)
	_ready_arms = true
	_spot = _player_at()
	_boil = SeaFx.boil(eco, 11.0)
	_boil.global_position = Vector3(_spot.x, 0.06, _spot.z)
	say("call", 4.0)


func _exit_tree() -> void:
	if is_instance_valid(_boil):
		_boil.queue_free()
	if _held:
		_let_go()


func _player_at() -> Vector3:
	return eco.player.global_position + (Vector3.ZERO if eco.player.seat else Vector3(0, 0.9, 0))


func feel(m: Mood) -> void:
	mood = m
	clock = 0.0


func live(dt: float) -> void:
	clock += dt
	var p := eco.player
	var safe := not (brain as LegendBrain).reachable() or SeaFloor.depth_at(data, p.global_position.x, p.global_position.z) < 16.0
	_calm = _calm + dt if safe else 0.0   # A wave over the head is no escape.
	safe = _calm > 2.5
	brain.target = p if mood == Mood.FIGHT and not safe else null
	match mood:
		Mood.OMEN:
			if clock > 9.0:
				feel(Mood.RISE)
				say("warn", 6.0)
				eco.heavy_step.emit(_player_at(), 2.0)
				_take_posts()
				for i in 8:
					var t := arms[i]
					get_tree().create_timer(i * 0.45, false).timeout.connect(func() -> void:
						if is_instance_valid(t) and not dead and mood != Mood.LEAVE:
							t.go(Tentacle.Act.RISE)
							SeaFx.splash(eco, t.post, 2.6)
							ocean.world.gameplay.sound(&"splash", t.post, 4.0))
				ocean.told("arms")
		Mood.RISE:
			if clock > 7.0:
				for t in arms:
					if t.act == Tentacle.Act.RISE:
						t.go(Tentacle.Act.SWAY)
				feel(Mood.LOOK)
		Mood.LOOK:
			still = still + dt if p.velocity.length() < 0.7 and (not p.seat is Boat or absf((p.seat as Boat).speed) < 0.7) else maxf(still - dt * 1.5, 0.0)
			if still > 11.0:
				spared = true
				ocean.legend_spared(self)
				leave()
			elif clock > 17.0:
				anger()
		Mood.FIGHT:
			if safe or Vector2(p.global_position.x - _spot.x, p.global_position.z - _spot.z).length() > 46.0:
				ocean.note_escape(dt)
				leave()
				return
			_fight(dt)
		Mood.LEAVE:
			if clock > 9.0:
				ocean.legend_left(self)


func anger() -> void:
	if mood in [Mood.LOOK, Mood.RISE]:
		say("warn", 5.0)
		ocean.told("angry")
		feel(Mood.FIGHT)
		_next = 1.0


func leave() -> void:
	if mood == Mood.LEAVE:
		return
	_let_go()
	for t in arms:
		t.go(Tentacle.Act.SINK if t.alive() else Tentacle.Act.SEVERED)
	SeaFx.ink(eco, Vector3(_spot.x, -5.0, _spot.z), 9.0)
	ocean.world.below.ink = 1.0
	say("hurt", 2.0)
	feel(Mood.LEAVE)


## The arms stand in a ring around the player.
func _take_posts() -> void:
	_spot = _player_at()
	for i in arms.size():
		arms[i].post = Vector3(_spot.x, 0, _spot.z) + arms[i].out * (11.0 + (i % 3) * 1.6)


func _fight(dt: float) -> void:
	_next -= dt
	var p := eco.player
	# The ring slowly follows a boat that rows on.
	var drift := (_player_at() - _spot) * Vector3(1, 0, 1)
	_spot += drift.limit_length(1.5) * dt
	for t in arms:
		if t.act == Tentacle.Act.SWAY:
			t.post = t.post.lerp(Vector3(_spot.x, 0, _spot.z) + t.out * 12.0, dt * 0.4)
	if _held:
		return
	if _busy:
		match _busy.act:
			Tentacle.Act.RAISE:
				if _busy.clock > 1.45:
					_busy.go(Tentacle.Act.SLAM)
					say("attack", 0.0)
			Tentacle.Act.SLAM:
				if _busy.clock > 0.34:
					_land(_busy)
					_busy.go(Tentacle.Act.REST)
			Tentacle.Act.REST:
				if _busy.clock > 2.6:
					_busy.go(Tentacle.Act.SWAY)
					_busy = null
			_:
				_busy = null
		return
	if _next > 0.0:
		return
	_next = randf_range(1.6, 3.0)
	var free := arms.filter(func(t: Tentacle) -> bool: return t.act == Tentacle.Act.SWAY)
	if free.is_empty():
		return
	free.sort_custom(func(a: Tentacle, b: Tentacle) -> bool: return a.post.distance_squared_to(p.global_position) < b.post.distance_squared_to(p.global_position))
	var arm: Tentacle = free[randi() % mini(3, free.size())]
	if p.seat == null and p.mode == Player.Mode.SWIM and randf() < 0.45:
		_held = arm
		_grip = 0.0
		arm.mark = _player_at()
		arm.go(Tentacle.Act.WRAP)
		return
	_busy = arm
	arm.mark = _player_at()
	arm.go(Tentacle.Act.RAISE)


func _land(t: Tentacle) -> void:
	var at := _player_at()
	var end := t.post + (t.mark - t.post).limit_length(18.0)
	SeaFx.splash(eco, end, 3.5)
	SeaFx.splash(eco, t.post.lerp(end, 0.55), 2.2)
	ocean.world.gameplay.sound(&"splash", end, 6.0)
	eco.heavy_step.emit(end, 2.2)
	var q := Geometry3D.get_closest_point_to_segment(Vector3(at.x, 0, at.z), Vector3(t.post.x, 0, t.post.z), Vector3(end.x, 0, end.z) + (end - t.post).normalized() * 1.5)
	if Vector2(q.x - at.x, q.z - at.z).length() > (2.3 if eco.player.seat else 1.7) or at.y < -3.2:
		return
	if eco.player.seat is Boat:
		(eco.player.seat as Boat).damage(def.damage, t.post)
		eco.player.hurt(def.damage * 0.25, "Crushed by the kraken")
	else:
		eco.player.take_hit(def.damage, t.post, "Crushed by the kraken")


func _hold(delta: float) -> void:
	var p := eco.player
	_grip += delta
	var at := _player_at()
	if _grip < 1.3:   # Time to swim clear of it.
		_held.mark = _held.mark.move_toward(at, delta * 2.6)
		if _grip > 1.2 and _held.mark.distance_to(at) > 1.9:
			_let_go()
		return
	if p.health <= 0.0 or p.seat or _grip > 7.0:
		_let_go()
		return
	var down := Vector3(global_position.x - at.x, -5.0, global_position.z - at.z).normalized()
	p.velocity = down * 2.3
	p.global_position += down * 1.7 * delta
	_held.mark = at
	p.hurt(4.0 * delta, "Dragged down by the kraken", false)
	if fmod(_grip, 1.2) < delta:
		eco.heavy_step.emit(at, 0.7)


func _let_go() -> void:
	if _held and _held.alive() and mood == Mood.FIGHT:
		_held.go(Tentacle.Act.SWAY)
	_held = null
	_next = 3.5


func _physics_process(delta: float) -> void:
	super(delta)
	if not _ready_arms:
		return
	var cam := eco.focus
	for t in arms:
		t.near = _seen or t.is_up() or t.act == Tentacle.Act.RISE
	if dead:
		for t in arms:
			_seat(t)
			t.advance(delta)
		return
	# The body hangs below the ring, turned so that one eye looks up at the boat.
	var floor_y := data.height_at(_spot.x, _spot.z) + 4.0
	var y := maxf(-REACH_DOWN if mood in [Mood.RISE, Mood.LOOK, Mood.FIGHT] else -44.0, floor_y)
	if mood == Mood.OMEN:
		y = maxf(lerpf(-46.0, -REACH_DOWN - 7.0, clampf(clock / 9.0, 0.0, 1.0)), floor_y)
	var goal := Vector3(_spot.x, y + sin(clock * 0.6) * 0.5, _spot.z) + Vector3(4.5, 0, 0)
	var before := global_position
	global_position = global_position.lerp(goal, 1.0 - exp(-delta * (0.55 if mood != Mood.LEAVE else 0.35)))
	velocity3 = (global_position - before) / maxf(delta, 0.001)
	speed = velocity3.length()
	var to := cam - global_position
	yaw = lerp_angle(yaw, atan2(to.x, to.z) + 1.1, 1.0 - exp(-delta * 0.5))
	pitch = lerpf(pitch, -0.55, delta * 0.5)
	_pose()
	if _held:
		_hold(delta)
	for t in arms:
		_seat(t)
		t.advance(delta)
	if is_instance_valid(_boil):
		_boil.global_position = Vector3(_spot.x, 0.06, _spot.z)
		_boil.emitting = mood in [Mood.OMEN, Mood.RISE]
	_froth -= delta
	if _froth < 0.0:   # Foam where the arms break the surface.
		_froth = 0.45
		for t in arms:
			if t.is_up() or t.act == Tentacle.Act.RISE:
				SeaFx.foam(eco, Vector3(t.post.x, 0, t.post.z), 1.5)
	var dark := clampf(1.0 - eco.player.global_position.distance_to(_spot) / 40.0, 0.0, 1.0)
	ocean.world.below.ink = maxf(ocean.world.below.ink, 0.10 * dark if mood != Mood.LEAVE else 0.0)


func _seat(t: Tentacle) -> void:
	if t.act == Tentacle.Act.SEVERED:   # What is left curls up under the body.
		t.root = t.root.lerp(global_position + t.out * 1.7 - Vector3(0, 1.0, 0), 0.08)
	else:
		var local := _model.global_basis.orthonormalized() * Vector3(t.out.x * 1.7, t.out.z * 1.7, 3.0)
		t.root = global_position + local


func _on_thrust(from: Vector3, dir: Vector3, reach: float, hits: Array[Creature]) -> void:
	if self in hits:
		return
	if _held:
		_cut(_held, 20.0)
		return
	var best: Tentacle
	var gap := reach + 1.4
	for t in arms:
		if t.alive():
			var to := t.nearest(from) - from
			if to.length() < gap and (to.length() < 1.6 or to.normalized().dot(dir) > 0.35):
				gap = to.length()
				best = t
	if best:
		_cut(best, 20.0)


func _cut(t: Tentacle, amount: float) -> void:
	anger()
	var at := t.nearest(_player_at())
	SeaFx.ink(eco, at, 0.7)
	eco.creature_hit.emit(self)
	eco.player.combat.swung.emit(true)
	if not t.hit(amount * eco.player.combat.strength):
		if t == _held and randf() < 0.6:
			_let_go()
		return
	lost += 1
	if t == _held:
		_held = null
		_next = 3.0
	if t == _busy:
		_busy = null
	say("hurt", 4.0)
	SeaFx.ink(eco, at, 3.0)
	SeaFx.splash(eco, at, 3.0)
	var g := ocean.world.gameplay
	g.drop_stack(ItemStack.make(&"kraken_flesh", 2, 0.7), Vector3(at.x, 0.05, at.z), true)
	g.drop_stack(ItemStack.make(&"kraken_ink", 1, 0.7), Vector3(at.x + 0.8, 0.05, at.z), true)
	if lost >= 3 and not dead:
		ocean.legend_beaten(self)
		leave()


func take_hit(amount: float, from: Node3D) -> void:
	super(amount, from)
	anger()
	if dead:
		_let_go()
		for t in arms:
			t.go(Tentacle.Act.SINK)
		ocean.legend_slain(self)
