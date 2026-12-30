class_name Herd
extends RefCounted
## A group of one species that lives around a home point and shares alarms and hunting turns.

var key := ""
var def: SpeciesDef
var home := Vector3.ZERO
var members: Array[Creature] = []
var birds: Array[Bird] = []
var alarm_until := 0.0          ## Game seconds until which the group is on the run.
var alarm_from := Vector3.ZERO
var angry_until := 0.0          ## Territorial groups fight back together.
var hunter: Creature            ## Only one pack member attacks at a time.
var hunter_until := 0.0


func alive() -> int:
	var n := birds.size()
	for m in members:
		if is_instance_valid(m) and not m.dead:
			n += 1
	return n


func centre() -> Vector3:
	var c := Vector3.ZERO
	var n := 0
	for m in members:
		if is_instance_valid(m) and not m.dead:
			c += m.global_position
			n += 1
	return c / n if n > 0 else home


func alarm(from: Vector3, now: float, seconds: float) -> void:
	alarm_from = from
	alarm_until = maxf(alarm_until, now + seconds)


## Gives one member the right to attack for a while.
func take_turn(who: Creature, now: float, seconds: float) -> bool:
	if hunter == who:
		return now < hunter_until
	if is_instance_valid(hunter) and not hunter.dead and now < hunter_until + 0.8:
		return false
	hunter = who
	hunter_until = now + seconds
	return true
