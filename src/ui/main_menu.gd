extends Control
## Title screen: continue, new world (slot and seed), load, settings, quit.

var _column := VBoxContainer.new()
var _panel_host := CenterContainer.new()


func _ready() -> void:
	theme = UiKit.theme()
	set_anchors_preset(PRESET_FULL_RECT)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var bg := TextureRect.new()
	bg.texture = load("res://assets/textures/menu_background.jpg")
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.set_anchors_preset(PRESET_FULL_RECT)
	add_child(bg)
	var g := GradientTexture2D.new()
	g.gradient = Gradient.new()
	g.gradient.set_color(0, Color(0.01, 0.012, 0.014, 0.93))
	g.gradient.set_color(1, Color(0.01, 0.012, 0.014, 0.0))
	g.fill_to = Vector2(0.72, 0)
	var shade := TextureRect.new()
	shade.texture = g
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.set_anchors_preset(PRESET_FULL_RECT)
	add_child(shade)
	_column.position = Vector2(110, 0)
	_column.anchor_top = 0.5
	_column.anchor_bottom = 0.5
	_column.grow_vertical = Control.GROW_DIRECTION_BOTH
	_column.add_theme_constant_override("separation", 12)
	add_child(_column)
	_column.add_child(UiKit.label("HOLLOWMERE", 76, UiKit.GOLD, true))
	_column.add_child(UiKit.label("A shop at the edge of the known world", 25, UiKit.DIM))
	var gap := Control.new()
	gap.custom_minimum_size.y = 34
	_column.add_child(gap)
	var newest := SaveManager.newest_slot()
	var cont := UiKit.button("Continue", func() -> void: Session.load_slot(newest))
	cont.disabled = newest < 0
	_column.add_child(cont)
	_column.add_child(UiKit.button("New world", _show_new))
	var load_b := UiKit.button("Load world", _show_load)
	load_b.disabled = newest < 0
	_column.add_child(load_b)
	_column.add_child(UiKit.button("Settings", _show_settings))
	_column.add_child(UiKit.button("Quit", func() -> void: get_tree().quit()))
	for c in _column.get_children():
		if c is Button:
			c.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_panel_host.set_anchors_preset(PRESET_FULL_RECT)
	_panel_host.offset_left = 520
	_panel_host.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_panel_host)
	var ver := UiKit.label("v%s  Milestone 1: the open world" % ProjectSettings.get_setting("application/config/version"), 17, UiKit.DIM)
	ver.set_anchors_and_offsets_preset(PRESET_BOTTOM_LEFT, PRESET_MODE_MINSIZE, 24)
	ver.grow_vertical = Control.GROW_DIRECTION_BEGIN
	add_child(ver)
	((_column.get_child(3) if newest >= 0 else _column.get_child(4)) as Button).grab_focus()


func _swap(c: Control) -> void:
	for old in _panel_host.get_children():
		old.queue_free()
	if c:
		_panel_host.add_child(c)


func _panel(title: String) -> VBoxContainer:
	var p := PanelContainer.new()
	p.custom_minimum_size.x = 640
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	p.add_child(v)
	v.add_child(UiKit.label(title, 32, UiKit.GOLD, true))
	_swap(p)
	return v


func _show_new() -> void:
	var v := _panel("New world")
	var slot := SaveManager.free_slot()
	if slot < 0:
		v.add_child(UiKit.label("All %d save slots are in use. Delete one under Load world first." % SaveManager.SLOTS))
		v.add_child(UiKit.button("Load world", _show_load))
		return
	v.add_child(UiKit.label("World seed", 21, UiKit.DIM))
	var e := LineEdit.new()
	e.placeholder_text = "Leave empty for a random world"
	e.max_length = 40
	v.add_child(e)
	var start := func(_t := "") -> void: Session.start_new(slot, WorldGenerator.seed_from_text(e.text))
	e.text_submitted.connect(start)
	v.add_child(UiKit.label("The same seed always grows the same land. Saved in slot %d." % (slot + 1), 19, UiKit.DIM))
	v.add_child(UiKit.button("Begin", func() -> void: start.call()))
	e.grab_focus()


func _show_load() -> void:
	var v := _panel("Load world")
	for s in SaveManager.SLOTS:
		var d := SaveManager.read(s)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		if d.is_empty():
			row.add_child(UiKit.label("%d.  Empty" % (s + 1), 21, UiKit.DIM))
		else:
			var mins := int(d.get("playtime", 0.0)) / 60
			var b := UiKit.button("%d.  Day %d, seed %d, %dh %02dm played" % [s + 1, int(d.get("day", 1)), int(d.seed), mins / 60, mins % 60], func() -> void: Session.load_slot(s), 470)
			b.alignment = HORIZONTAL_ALIGNMENT_LEFT
			b.tooltip_text = "Saved %s" % d.get("saved_at", "")
			row.add_child(b)
			var del := UiKit.button("Delete", Callable(), 110)
			del.pressed.connect(func() -> void:
				if del.text == "Sure?":
					SaveManager.erase(s)
					_show_load()
				else:
					del.text = "Sure?")
			row.add_child(del)
		v.add_child(row)


func _show_settings() -> void:
	var p := SettingsPanel.new()
	p.closed.connect(_swap.bind(null))
	_swap(p)
