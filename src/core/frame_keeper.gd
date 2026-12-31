class_name FrameKeeper
extends Node
## Lowers the resolution of the 3D picture while the graphics card cannot keep up, and raises it again when it can.
## The interface always stays sharp. Works on the measured time of the graphics card, so a slow processor does not blur the picture.

const LEAST := 0.5
const STEP := 0.07

var factor := 1.0                 ## Share of the chosen render scale in use right now.
var _sum := 0.0
var _n := 0
var _wait := 4.0
var _patience := 4.0              ## Seconds of spare time before the picture gets sharper again.
var _spare := 0.0


func _process(delta: float) -> void:
	var vp := get_viewport()
	if not Settings.get_value("hold_frames") or DisplayServer.get_name() == "headless" or vp.disable_3d or get_tree().paused:
		_wait = 2.0
		return
	RenderingServer.viewport_set_measure_render_time(vp.get_viewport_rid(), true)
	_sum += RenderingServer.viewport_get_measured_render_time_gpu(vp.get_viewport_rid())
	_n += 1
	_wait -= delta
	if _wait > 0.0:
		return
	var ms := _sum / _n
	_sum = 0.0
	_n = 0
	_wait = 1.0
	judge(ms, 1000.0 / float(Settings.get_value("frame_target")))


## Decides from the average time of the last second. Separate, so that it can be tested without a graphics card.
func judge(ms: float, budget: float) -> void:
	var before := factor
	if ms > budget * 0.95:
		factor = maxf(factor - STEP * (2.0 if ms > budget * 1.4 else 1.0), LEAST)
		if _spare > 0.0 and _spare < 1.0:
			_patience = minf(_patience * 2.0, 60.0)   # It was sharpened too early.
		_spare = 0.0
	elif ms < budget * 0.7:
		_spare += 1.0
		if _spare >= _patience and factor < 1.0:
			factor = minf(factor + STEP, 1.0)
			_spare = 0.5
	if factor != before:
		Settings.apply_scale()
