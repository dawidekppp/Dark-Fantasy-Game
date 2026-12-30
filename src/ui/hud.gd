class_name Hud
extends CanvasLayer
## In-game overlay: vitals, compass, clock, place names, messages and the death fade.

var goal := ""                     ## Name and distance of the tracked place.
var task := ""                     ## Next goal of the journal.
var _bars := {}
var _goal := UiKit.shadowed(UiKit.label("", 19, Color(0.93, 0.62, 0.45)))
var _task := UiKit.shadowed(UiKit.label("", 19, UiKit.DIM))
var _compass := Compass.new()
var _clock := UiKit.shadowed(UiKit.label("", 21, UiKit.BONE))
var _place := UiKit.shadowed(UiKit.label("", 44, UiKit.GOLD, true))
var _place_sub := UiKit.shadowed(UiKit.label("", 23, UiKit.BONE))
var _toast := UiKit.shadowed(UiKit.label("", 23, UiKit.BONE))
var _debug := UiKit.shadowed(UiKit.label("", 18, UiKit.BONE))
var _fade := ColorRect.new()
var _fade_text := UiKit.label("", 40, UiKit.BONE, true)
var _banner: Tween
var _toast_tween: Tween


func _init() -> void:
	layer = 5


func _ready() -> void:
	var root := Control.new()
	root.theme = UiKit.theme()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT, Control.PRESET_MODE_MINSIZE, 34)
	v.grow_vertical = Control.GROW_DIRECTION_BEGIN
	v.add_theme_constant_override("separation", 7)
	root.add_child(v)
	for b: Array in [["breath", UiKit.TIDE, 190.0], ["stamina", UiKit.MOSS, 240.0], ["health", UiKit.BLOOD, 290.0]]:
		var p := ProgressBar.new()
		p.show_percentage = false
		p.custom_minimum_size = Vector2(b[2], 11)
		p.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		p.add_theme_stylebox_override("background", UiKit.box(Color(0.02, 0.02, 0.02, 0.62), Color(0.5, 0.43, 0.3, 0.5), 1, 0))
		p.add_theme_stylebox_override("fill", UiKit.box(b[1], Color.TRANSPARENT, 0, 0))
		v.add_child(p)
		_bars[b[0]] = p
	_compass.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_compass.offset_left = -290
	_compass.offset_right = 290
	_compass.offset_top = 22
	_compass.offset_bottom = 74
	root.add_child(_compass)
	_clock.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 30)
	_clock.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_clock.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	root.add_child(_clock)
	_goal.anchor_right = 1.0
	_goal.offset_top = 78
	_goal.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(_goal)
	_task.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 30)
	_task.offset_top = 104
	_task.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_task.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	root.add_child(_task)
	for l: Array in [[_place, 0.21], [_place_sub, 0.285], [_toast, 0.80]]:
		var lab: Label = l[0]
		lab.anchor_left = 0.0
		lab.anchor_right = 1.0
		lab.anchor_top = l[1]
		lab.anchor_bottom = l[1]
		lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lab.modulate.a = 0.0
		root.add_child(lab)
	_debug.position = Vector2(30, 24)
	root.add_child(_debug)
	_fade.color = Color(0.01, 0.01, 0.012, 1)
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.modulate.a = 0.0
	root.add_child(_fade)
	_fade_text.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_fade_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_fade.add_child(_fade_text)


func update_state(player: Player, yaw: float, env: EnvironmentController, markers: Array[Dictionary], debug_text: String) -> void:
	for k: String in ["health", "stamina", "breath"]:
		var v: float = player.get(k)
		var bar: ProgressBar = _bars[k]
		bar.value = v
		var idle := v > 99.5
		bar.modulate.a = move_toward(bar.modulate.a, 0.0 if idle and k != "health" else (0.55 if idle else 1.0), 0.03)
	_compass.yaw = yaw
	_compass.markers = markers
	_compass.queue_redraw()
	_clock.text = "Day %d   %s\n%s   %d°C" % [env.day, env.clock_text(), env.weather_title(), roundi(env.temperature)]
	_goal.text = goal
	_task.text = "Next: %s" % task if task != "" else ""
	_debug.text = debug_text


func announce(title: String, sub: String) -> void:
	_place.text = title
	_place_sub.text = sub
	if _banner:
		_banner.kill()
	_banner = create_tween()
	_banner.tween_method(func(a: float) -> void:
		_place.modulate.a = a
		_place_sub.modulate.a = a, 0.0, 1.0, 1.1)
	_banner.tween_interval(3.0)
	_banner.tween_method(func(a: float) -> void:
		_place.modulate.a = a
		_place_sub.modulate.a = a, 1.0, 0.0, 1.6)


func toast(text: String) -> void:
	_toast.text = text
	if _toast_tween:
		_toast_tween.kill()
	_toast_tween = create_tween()
	_toast_tween.tween_property(_toast, "modulate:a", 1.0, 0.25)
	_toast_tween.tween_interval(3.2)
	_toast_tween.tween_property(_toast, "modulate:a", 0.0, 0.9)


func fade(to: float, seconds: float, text := "") -> void:
	_fade_text.text = text
	var t := create_tween()
	t.tween_property(_fade, "modulate:a", to, seconds)
	await t.finished


class Compass extends Control:
	var yaw := 0.0
	var markers: Array[Dictionary] = []   # {angle, color}
	const NAMES := {0: "N", 45: "NE", 90: "E", 135: "SE", 180: "S", 225: "SW", 270: "W", 315: "NW"}
	var _font := UiKit.title_font(700)

	func _init() -> void:
		mouse_filter = MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var heading := fposmod(-rad_to_deg(yaw), 360.0)
		var mid := size.x * 0.5
		draw_line(Vector2(0, 33), Vector2(size.x, 33), Color(0.75, 0.66, 0.46, 0.35), 1.0)
		for d in range(0, 360, 15):
			var off := wrapf(d - heading, -180.0, 180.0)
			if absf(off) > 72.0:
				continue
			var x := mid + off * 4.0
			var a := smoothstep(72.0, 40.0, absf(off))
			if NAMES.has(d):
				var big := d % 90 == 0
				var s := 22 if big else 15
				var w := _font.get_string_size(NAMES[d], HORIZONTAL_ALIGNMENT_LEFT, -1, s).x
				for q: Array in [[Vector2(1, 2), Color(0, 0, 0, a * 0.8)], [Vector2.ZERO, Color(UiKit.GOLD if big else UiKit.BONE, a)]]:
					draw_string(_font, Vector2(x - w * 0.5, 25) + q[0], NAMES[d], HORIZONTAL_ALIGNMENT_LEFT, -1, s, q[1])
			draw_line(Vector2(x, 33), Vector2(x, 39 if d % 45 == 0 else 36), Color(0.85, 0.78, 0.6, a * 0.8), 1.0)
		for m in markers:
			var off := wrapf(rad_to_deg(m.angle) - heading, -180.0, 180.0)
			if absf(off) < 72.0:
				var x := mid + off * 4.0
				if m.get("goal", false):
					draw_colored_polygon(PackedVector2Array([Vector2(x, 31), Vector2(x + 8, 18), Vector2(x - 8, 18)]), m.color)
					continue
				if m.get("icon", "") != "":
					PlaceInfo.draw(self, m.icon, Vector2(x, 47), 6.5, Color(m.color, m.color.a * smoothstep(72.0, 40.0, absf(off))))
					continue
				draw_colored_polygon(PackedVector2Array([Vector2(x, 38), Vector2(x + 5, 44), Vector2(x, 50), Vector2(x - 5, 44)]), Color(m.color, smoothstep(72.0, 40.0, absf(off))))
