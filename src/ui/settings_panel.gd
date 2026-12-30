class_name SettingsPanel
extends PanelContainer
## Settings form used by the main menu and the pause menu. Changes apply and save immediately.

signal closed

var _rows := GridContainer.new()


func _init() -> void:
	theme = UiKit.theme()
	custom_minimum_size = Vector2(760, 0)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	add_child(v)
	v.add_child(UiKit.label("Settings", 32, UiKit.GOLD, true))
	_rows.columns = 2
	_rows.add_theme_constant_override("h_separation", 30)
	_rows.add_theme_constant_override("v_separation", 8)
	v.add_child(_rows)
	var q := OptionButton.new()
	for n in Settings.QUALITY_NAMES:
		q.add_item(n)
	q.selected = Settings.get_value("quality")
	q.item_selected.connect(func(i: int) -> void: Settings.set_value("quality", i))
	_row("Graphics quality", q)
	_check("Fullscreen", "fullscreen")
	_check("Vertical sync", "vsync")
	_slider("Render scale", "render_scale", 0.5, 1.0, 0.05, true)
	_slider("View distance", "view_distance", 0.5, 1.5, 0.1, true)
	_slider("Field of view", "fov", 55.0, 95.0, 1.0, false)
	_slider("Brightness", "brightness", 0.6, 1.8, 0.05, true)
	_slider("Mouse sensitivity", "mouse_sensitivity", 0.2, 3.0, 0.05, true)
	_check("Invert vertical look", "invert_y")
	_slider("Master volume", "master_volume", 0.0, 1.0, 0.05, true)
	_slider("Music volume", "music_volume", 0.0, 1.0, 0.05, true)
	_slider("World volume", "ambience_volume", 0.0, 1.0, 0.05, true)
	_check("Show frame rate", "show_fps")
	v.add_child(UiKit.button("Back", func() -> void: closed.emit()))


func _row(text: String, c: Control) -> void:
	var l := UiKit.label(text)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rows.add_child(l)
	c.custom_minimum_size.x = 330
	_rows.add_child(c)


func _check(text: String, key: String) -> void:
	var b := CheckButton.new()
	b.button_pressed = Settings.get_value(key)
	b.toggled.connect(func(on: bool) -> void: Settings.set_value(key, on))
	_row(text, b)


func _slider(text: String, key: String, lo: float, hi: float, step: float, percent: bool) -> void:
	var h := HBoxContainer.new()
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = step
	s.value = Settings.get_value(key)
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var show_value := func(v: float) -> String: return "%d%%" % roundi(v * 100.0) if percent else str(roundi(v))
	var l := UiKit.label(show_value.call(s.value), 19, UiKit.DIM)
	l.custom_minimum_size.x = 62
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	s.value_changed.connect(func(v: float) -> void:
		l.text = show_value.call(v)
		Settings.set_value(key, v))
	h.add_child(s)
	h.add_child(l)
	_row(text, h)
