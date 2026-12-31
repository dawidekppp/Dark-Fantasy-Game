class_name CreatureLod
extends RefCounted
## How often a creature thinks, moves and animates, by its size and its distance from the player.
## A rabbit is dead weight 80 m away, a giant is still worth watching at 600 m, so every distance grows with the body.
## Used by Creature and by every subclass. Make one per creature and call step() from _physics_process.

## Near, middle, far and asleep. Asleep creatures keep their place and wake when the player comes back.
enum Level { NEAR, MIDDLE, FAR, ASLEEP }

const REACH: Array[float] = [70.0, 130.0, 240.0]             ## Far edge of each level for a body up to 2 m tall.
const MOVE: Array[float] = [0.0, 0.05, 0.1, 0.5]             ## Seconds between moves. 0 = every physics step.
const THINK: Array[float] = [0.14, 0.4, 0.8, 3.0]
const ANIMATE: Array[float] = [0.0, 0.033, 0.1, INF]

var level := Level.NEAR
var scale := 1.0                    ## Factor on REACH.
var _move := randf() * 0.05         ## Random starts keep a herd from working in the same frame.
var _think := randf() * 0.2
var _anim := 0.0


func _init(height: float) -> void:
	scale = clampf(height / 2.0, 1.0, 9.0)


## Counts time and picks the level. Returns the seconds to move by now, or 0 when this step can be skipped.
func step(delta: float, distance: float) -> float:
	var now := Level.ASLEEP
	for i in 3:   # A level is left a little later than it is entered, so nothing flickers between two.
		if distance < REACH[i] * scale * (1.06 if level <= i else 1.0):
			now = i as Level
			break
	level = now
	_think += delta
	_anim += delta
	_move += delta
	if _move < MOVE[level]:
		return 0.0
	var dt := _move
	_move = 0.0
	return dt


## Seconds since the last thought when it is time for a new one, otherwise 0.
func thought() -> float:
	if _think < THINK[level]:
		return 0.0
	var dt := _think
	_think = 0.0
	return dt


## Moves the animation on. The player has to be in MANUAL mode (see manual()).
func animate(player: AnimationPlayer, seen: bool) -> void:
	if not seen:
		_anim = 0.0
	elif _anim >= ANIMATE[level]:
		player.advance(_anim)
		_anim = 0.0


static func manual(player: AnimationPlayer) -> void:
	player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL


## Metres up to which a body of this height is drawn at all.
static func draw_distance(height: float) -> float:
	return clampf(height * 190.0, 70.0, 700.0) if height < 6.0 else clampf(height * 110.0, 700.0, 1900.0)
