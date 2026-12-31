class_name LoadingScreen
extends CanvasLayer

var _bar := ProgressBar.new()
var _text := UiKit.label("", 23, UiKit.DIM)
var _root := ColorRect.new()


func _init() -> void:
	layer = 20


func _ready() -> void:
	_root.color = Color(0.02, 0.021, 0.024)
	_root.theme = UiKit.theme()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	var c := CenterContainer.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(c)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 18)
	c.add_child(v)
	var away := Session.place
	if not away.is_empty():
		_backdrop(away.kind)
	var t := UiKit.label("HOLLOWMERE" if away.is_empty() else String(away.name).to_upper(), 54, UiKit.GOLD, true)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	if not away.is_empty() or Session.arriving:
		var s := UiKit.label(Regions.of(away.kind).text if not away.is_empty() else "The road home", 23, UiKit.BONE)
		s.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		s.custom_minimum_size.x = 760
		s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(UiKit.shadowed(s))
	_bar.custom_minimum_size = Vector2(520, 6)
	_bar.show_percentage = false
	_bar.max_value = 1.0
	_bar.step = 0.001
	_bar.add_theme_stylebox_override("background", UiKit.box(Color(0.12, 0.11, 0.1), Color.TRANSPARENT, 0, 0))
	_bar.add_theme_stylebox_override("fill", UiKit.box(UiKit.GOLD, Color.TRANSPARENT, 0, 0))
	v.add_child(_bar)
	_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_text)


## A dim view of the land the player is on the way to.
func _backdrop(kind: String) -> void:
	var p := ExpeditionPanel.picture(kind, Vector2.ZERO)
	p.set_anchors_preset(Control.PRESET_FULL_RECT)
	p.modulate = Color(0.42, 0.42, 0.45)
	_root.add_child(p)
	_root.move_child(p, 0)


func report(f: float, message: String) -> void:
	_bar.value = f
	_text.text = message


func dismiss() -> void:
	var t := create_tween()
	t.tween_property(_root, "modulate:a", 0.0, 0.9)
	t.tween_callback(queue_free)
