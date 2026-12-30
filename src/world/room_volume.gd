class_name RoomVolume
extends ReflectionProbe
## An indoor space. Replaces the light of the open sky with a dim fill, so rooms and caves are lit by windows, fires and candles.

const FILL := {home = Color(0.62, 0.55, 0.46), ruin = Color(0.50, 0.52, 0.52), cave = Color(0.28, 0.34, 0.42)}
var kind: StringName = &"home"
var _daylight := -1.0


func _init() -> void:
	interior = true
	update_mode = ReflectionProbe.UPDATE_ONCE
	ambient_mode = ReflectionProbe.AMBIENT_COLOR
	intensity = 0.6
	max_distance = 1.0
	cull_mask = 0       # Nothing has to be rendered: the probe only supplies darkness and a fill colour.
	blend_distance = 0.35


func _ready() -> void:
	ambient_color = FILL[kind]
	set_daylight(1.0)


func _enter_tree() -> void:
	Rooms.add(self)


func _exit_tree() -> void:
	Rooms.remove(self)


func holds(p: Vector3) -> bool:
	var q := (global_transform.affine_inverse() * p).abs()
	return q.x < size.x * 0.5 and q.y < size.y * 0.5 and q.z < size.z * 0.5


func set_daylight(amount: float) -> void:
	if absf(amount - _daylight) < 0.02:
		return
	_daylight = amount
	match kind:
		&"cave": ambient_color_energy = 0.42
		&"ruin": ambient_color_energy = lerpf(0.06, 0.95, amount)
		_: ambient_color_energy = lerpf(0.17, 0.72, amount)
