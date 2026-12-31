class_name SettingsPanel
extends PanelContainer
## Settings form used by the main menu and the pause menu. Changes apply and save immediately.

signal closed

var page := "Graphics"
var _tabs := HBoxContainer.new()
var _rows := GridContainer.new()
var _back := HBoxContainer.new()
var _waiting := ""                  ## Action that gets the next key.
var _waiting_button: Button


func _init() -> void:
	theme = UiKit.theme()
	custom_minimum_size = Vector2(820, 0)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	add_child(v)
	v.add_child(UiKit.label("Settings", 32, UiKit.GOLD, true))
	_tabs.add_theme_constant_override("separation", 6)
	v.add_child(_tabs)
	_rows.columns = 2
	_rows.add_theme_constant_override("h_separation", 30)
	_rows.add_theme_constant_override("v_separation", 8)
	v.add_child(GamePanel.scroll(_rows, 520, 760))
	_back.add_theme_constant_override("separation", 10)
	v.add_child(_back)
	_fill()


func _fill() -> void:
	_waiting = ""
	GamePanel.clear(_tabs)
	GamePanel.clear(_rows)
	GamePanel.clear(_back)
	for t: String in ["Graphics", "Sound", "Controls", "Game"]:
		var b := GamePanel.small_button(t, func() -> void:
			page = t
			_fill(), 150)
		b.disabled = page == t
		_tabs.add_child(b)
	_back.add_child(UiKit.button("Back", func() -> void: closed.emit(), 220))
	call("_show_" + page.to_lower())


func _show_graphics() -> void:
	_choice("Graphics quality", "preset", Settings.QUALITY_NAMES, range(Settings.QUALITY_NAMES.size()))
	_check("Fullscreen", "fullscreen")
	_check("Vertical sync", "vsync")
	_check("Hold the frame rate", "hold_frames", "Lowers the resolution of the 3D picture for a moment whenever the graphics card cannot keep up.")
	_choice("Frame rate to hold", "frame_target", ["30", "45", "60", "90", "120"], [30, 45, 60, 90, 120])
	_slider("Render scale", "render_scale", 0.5, 1.0, 0.05, true)
	_slider("View distance", "view_distance", 0.5, 1.5, 0.1, true)
	_slider("Field of view", "fov", 55.0, 95.0, 1.0, false)
	_slider("Brightness", "brightness", 0.6, 1.8, 0.05, true)
	_check("Show frame rate", "show_fps")


func _show_sound() -> void:
	_slider("Master volume", "master_volume", 0.0, 1.0, 0.05, true)
	_slider("Music", "music_volume", 0.0, 1.0, 0.05, true)
	_slider("World, weather and animals", "ambience_volume", 0.0, 1.0, 0.05, true)
	_slider("Work, trade and interface", "effects_volume", 0.0, 1.0, 0.05, true)


func _show_controls() -> void:
	_slider("Mouse sensitivity", "mouse_sensitivity", 0.2, 3.0, 0.05, true)
	_check("Invert vertical look", "invert_y")
	for a: String in Settings.REBIND:
		var b := GamePanel.small_button(Settings.key_name(a), Callable(), 200)
		b.pressed.connect(func() -> void:
			if _waiting_button and is_instance_valid(_waiting_button) and _waiting != "":
				_waiting_button.text = Settings.key_name(_waiting)
			_waiting = a
			_waiting_button = b
			b.text = "Press a key")
		_row(Settings.REBIND[a], b)
	_row("Strike, dodge", UiKit.label("Left and right mouse button", 20, UiKit.DIM))
	_back.add_child(UiKit.button("Original keys", func() -> void:
		Settings.reset_keys()
		_fill(), 220))


func _show_game() -> void:
	_check("Show the next goal", "show_goal")
	_check("Autosave every three minutes", "autosave")


func _input(e: InputEvent) -> void:
	if _waiting == "" or not e is InputEventKey or not e.pressed or e.is_echo():
		return
	get_viewport().set_input_as_handled()
	if e.physical_keycode not in [KEY_ESCAPE, KEY_F3]:
		Settings.rebind(_waiting, e.physical_keycode)
	_fill()


func _row(text: String, c: Control, hint := "") -> void:
	var l := UiKit.label(text)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if hint != "":
		l.tooltip_text = hint
		l.mouse_filter = Control.MOUSE_FILTER_STOP
		c.tooltip_text = hint
	_rows.add_child(l)
	c.custom_minimum_size.x = 330
	_rows.add_child(c)


func _choice(text: String, key: String, names: Array, options: Array) -> void:
	var q := OptionButton.new()
	for n: String in names:
		q.add_item(n)
	q.selected = options.find(Settings.get_value(key))
	q.item_selected.connect(func(i: int) -> void: Settings.set_value(key, options[i]))
	_row(text, q)


func _check(text: String, key: String, hint := "") -> void:
	var b := CheckButton.new()
	b.button_pressed = Settings.get_value(key)
	b.toggled.connect(func(on: bool) -> void: Settings.set_value(key, on))
	_row(text, b, hint)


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
