class_name HandWork
extends RefCounted
## One piece made by the player's own hands. The numbers behind CraftView:
##   strike  hit when the marker is in the middle          forge   the same, but only while the iron glows
##   beat    throw the shuttle when it is at the lit side  drag    long even strokes
##   turn    circles at a steady speed

var mode := "strike"
var progress := 0.0
var heat := 0.0
var phase := 0.0
var side := 1.0                    ## beat: end the shuttle has to reach.
var pace := 0.0                    ## drag and turn: smoothed speed, 1 = just right.
var last := -1.0                   ## Quality of the last hit, for the display.
var _rest := 0.0                    ## A hammer has to come up again before it can fall.
var _need := 10.0
var _sum := 0.0
var _weight := 0.0


static func start(kind: String, work: float) -> HandWork:
	var h := HandWork.new()
	h.mode = kind
	match kind:
		"drag": h._need = work * 0.34      # Screen heights the tool has to travel.
		"turn": h._need = work * 0.28      # Turns.
		_: h._need = clampf(roundf(work / 5.0), 5.0, 16.0)   # Hits.
	return h


func is_done() -> bool:
	return progress >= 1.0


## 0..1 for the work so far.
func score() -> float:
	return clampf(_sum / _weight, 0.0, 1.0) if _weight > 0.0 else 0.0


func marker() -> float:
	return 0.5 + 0.5 * sin(phase)


func advance(delta: float) -> void:
	_rest -= delta
	phase += delta * {strike = 3.4, forge = 3.0, beat = 3.8}.get(mode, 0.0) * (1.0 + progress * 0.35)
	heat = maxf(heat - delta * 0.055, 0.0)
	if mode in ["drag", "turn"]:
		pace = lerpf(pace, 0.0, 1.0 - exp(-delta * 3.0))


func reheat(delta: float) -> void:
	heat += delta * 0.4
	if heat > 1.0:   # Burnt iron crumbles.
		heat = 1.0
		_sum -= delta * 0.4


## A hit or throw. Returns how good it was.
func hit() -> float:
	if is_done() or _rest > 0.0:
		return 0.0
	_rest = 0.3
	var m := marker()
	var q := clampf(1.15 - absf(m - 0.5) * 3.0, 0.0, 1.0)
	if mode == "beat":
		q = clampf(1.15 - absf(m - (1.0 if side > 0.0 else 0.0)) * 2.6, 0.0, 1.0)
		if q > 0.05:
			side = -side
	var worth := 1.0
	if mode == "forge":
		worth = smoothstep(0.15, 0.45, heat)
		q *= worth
		heat = maxf(heat - 0.03, 0.0)
	last = q
	_sum += q
	_weight += 1.0
	progress += (0.35 + 0.65 * q) * (0.15 + 0.85 * worth) / _need
	return q


## `amount` in screen heights (drag) or turns (turn) moved in `delta` seconds.
func move(amount: float, delta: float) -> void:
	if is_done() or delta <= 0.0:
		return
	var speed := absf(amount) / delta / (1.5 if mode == "drag" else 0.8)
	pace = lerpf(pace, speed, 1.0 - exp(-delta * 9.0))
	var q := clampf(1.25 - absf(pace - 1.0) * 1.3, 0.0, 1.0)
	last = q
	_sum += q * absf(amount)
	_weight += absf(amount)
	progress += absf(amount) * (0.4 + 0.6 * q) / _need
