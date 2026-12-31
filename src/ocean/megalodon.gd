class_name Megalodon
extends SeaCreature
## "The Drowner". An old shark as long as a ship, with other people's harpoons in it. One in a sea, if that.
## First the water goes quiet, then something passes far below, then the fin. It bumps before it bites, and every charge
## is announced: the fin turns towards you, the roar comes through the hull, the jaw opens. It cannot turn while it charges.

enum Mood { ROAM, PASS, STALK, BUMP, LINE_UP, CHARGE, OVERSHOOT, LEAVE }

var ocean: Ocean
var mood := Mood.ROAM
var clock := 0.0
var bites := 0
var charges := 0
var _bumped := false
var _hit := false
var _line := Vector3.FORWARD
var _side := 1.0
var _hurt_away := false
var _wake := 0.0


func _make_brain() -> CreatureBrain:
	return LegendBrain.new(self)


func feel(m: Mood) -> void:
	mood = m
	clock = 0.0
	agile = 1.0
	breach = m in [Mood.STALK, Mood.LINE_UP]


## Called by its brain several times a second.
func live(dt: float) -> void:
	clock += dt
	var p := eco.player
	var here := _prey_at()
	var to := here - global_position
	var flat := Vector3(to.x, 0, to.z)
	var safe := _out_of_reach()
	if safe and mood in [Mood.BUMP, Mood.LINE_UP, Mood.CHARGE, Mood.OVERSHOOT]:
		feel(Mood.STALK)
	brain.target = p if mood in [Mood.STALK, Mood.BUMP, Mood.LINE_UP, Mood.CHARGE, Mood.OVERSHOOT] and not safe else null
	match mood:
		Mood.ROAM:
			_orbit(here, 130.0, -26.0, cruise())
			if clock > 14.0:
				feel(Mood.PASS)
				_line = flat.normalized().rotated(Vector3.UP, 0.22 * _side)
				say("call", 3.0)
		Mood.PASS:   # Straight past, well below: the first sight of it.
			var goal := here + _line * 90.0 + _line.rotated(Vector3.UP, PI * 0.5) * 11.0
			goal.y = maxf(here.y - 15.0, data.height_at(here.x, here.z) + 5.0)
			aim = goal - global_position
			pace = cruise() * 1.7
			if clock > 9.0 and Vector2(to.x, to.z).length() > 55.0 or clock > 34.0:
				feel(Mood.STALK)
				ocean.told("fin")
		Mood.STALK:
			var ring := lerpf(48.0, 24.0, clampf(clock / 26.0, 0.0, 1.0))
			_orbit(here, ring, -back * 0.5, cruise() * 1.35)
			if safe:
				ocean.note_escape(dt)
				if clock > 40.0:
					feel(Mood.LEAVE)
			elif clock > (16.0 if _bumped else 24.0):
				feel(Mood.LINE_UP if _bumped else Mood.BUMP)
		Mood.BUMP:   # Under the keel, close enough to feel it. Nobody gets hurt yet.
			aim = here + Vector3(0, -6.5, 0) + flat.normalized() * 25.0 - global_position
			pace = cruise() * 2.0
			if flat.length() < 9.0 and not _bumped:
				_bumped = true
				say("warn", 2.0)
				eco.heavy_step.emit(here, 2.6)
				if p.seat is Boat:
					(p.seat as Boat).damage(9.0, global_position)
				ocean.told("bump")
			if _bumped and flat.length() > 26.0 or clock > 16.0:
				_bumped = true
				feel(Mood.STALK)
		Mood.LINE_UP:   # The warning: out to forty metres, then it turns and opens its mouth.
			if clock < 7.0 and flat.length() < 40.0:
				aim = -flat.normalized() + Vector3(0, -0.05, 0)
				pace = cruise() * 2.0
			else:
				aim = to
				pace = 0.8
				agile = 1.7
				if stance != "gape":
					stance = "gape"
					say("warn", 7.0)
					eco.heavy_step.emit(here, 1.4)
					clock = 7.0
				if clock > 9.6 and forward3().dot(to.normalized()) > 0.93:
					stance = "idle"
					_line = to.normalized()
					_hit = false
					charges += 1
					feel(Mood.CHARGE)
					agile = 0.16
					say("attack", 6.0)
		Mood.CHARGE:
			aim = to if flat.length() > 12.0 else _line
			pace = sprint()
			breach = here.y > -3.0
			if not _hit and mouth().distance_to(here) < 3.6 * size:
				_bite(here)
			if clock > 1.0 and forward3().dot(to.normalized()) < -0.1 or clock > 8.0:
				feel(Mood.OVERSHOOT)
		Mood.OVERSHOOT:
			aim = Vector3(forward3().x, -0.22, forward3().z)
			pace = cruise() * 1.8
			if clock > 6.0:
				_side = -_side
				feel(Mood.LINE_UP if charges % 3 != 0 else Mood.STALK)
		Mood.LEAVE:
			aim = Vector3(-flat.normalized().x, -0.3, -flat.normalized().z)
			pace = cruise() * 1.8
			if clock > 30.0:
				ocean.legend_left(self)


func _physics_process(delta: float) -> void:
	super(delta)
	if dead or not _seen or global_position.y < -back * 1.5:
		return
	_wake -= delta   # The fin draws a line of foam.
	if _wake < 0.0 and speed > 2.0:
		_wake = 0.5
		SeaFx.foam(eco, global_position + Vector3(0, 0, 0), 0.9 + speed * 0.09)


func _prey_at() -> Vector3:
	var p := eco.player
	return p.global_position + (Vector3(0, -0.4, 0) if p.seat else Vector3(0, 0.9, 0))


## Shallow water, land, a cave: it is too big to follow.
func _out_of_reach() -> bool:
	var p := eco.player
	return p.health <= 0.0 or not (brain as LegendBrain).reachable() or SeaFloor.depth_at(data, p.global_position.x, p.global_position.z) < 7.5


func _orbit(mid: Vector3, r: float, y: float, v: float) -> void:
	var to := mid - global_position
	var flat := Vector3(to.x, 0, to.z)
	var d := flat.normalized().rotated(Vector3.UP, PI * 0.5 * _side) + flat.normalized() * clampf((flat.length() - r) / r * 1.6, -1.0, 1.0)
	d.y = clampf((y - global_position.y) * 0.06, -0.4, 0.4)
	if SeaFloor.depth_at(data, global_position.x + d.x * 20.0, global_position.z + d.z * 20.0) < 9.0:
		_side = -_side
	aim = d
	pace = v


func _bite(at: Vector3) -> void:
	_hit = true
	bites += 1
	play_once("attack")
	var p := eco.player
	SeaFx.splash(eco, at, 5.0)
	eco.heavy_step.emit(at, 3.0)
	if p.seat is Boat:
		(p.seat as Boat).damage(def.damage, global_position)
	elif p.global_position.distance_to(mouth()) < 4.4:
		p.take_hit(def.damage, global_position, "The Drowner took you")


func take_hit(amount: float, from: Node3D) -> void:
	super(amount, from)
	if dead:
		ocean.legend_slain(self)
	elif health < def.health * 0.45 and not _hurt_away:   # Driven off once. Whoever goes looking for it again finds it angry.
		_hurt_away = true
		ocean.legend_beaten(self)
		feel(Mood.LEAVE)
