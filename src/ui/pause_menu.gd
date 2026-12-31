class_name PauseMenu
extends CanvasLayer

signal resume_requested
signal save_requested
signal quit_requested
signal save_to(slot: int)
signal load_from(slot: int)

var _main := PanelContainer.new()
var _side: Control
var _help := UiKit.label("", 18, UiKit.DIM)
var _host := CenterContainer.new()
var info := UiKit.label("", 19, UiKit.DIM)


func _init() -> void:
	layer = 10
	visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0, 0, 0, 0.55)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	_host.set_anchors_preset(Control.PRESET_FULL_RECT)
	_host.theme = UiKit.theme()
	add_child(_host)
	_host.add_child(_main)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	_main.add_child(v)
	v.add_child(UiKit.label("Paused", 34, UiKit.GOLD, true))
	v.add_child(info)
	v.add_child(UiKit.button("Resume", func() -> void: resume_requested.emit()))
	v.add_child(UiKit.button("Save", func() -> void: save_requested.emit()))
	v.add_child(UiKit.button("Save and load", open_saves))
	v.add_child(UiKit.button("Settings", _open_settings))
	v.add_child(UiKit.button("Save and quit to menu", func() -> void: quit_requested.emit()))
	v.add_child(_help)
	Settings.changed.connect(_write_help)
	_write_help()


func _write_help() -> void:
	var k := func(a: String) -> String: return Settings.key_name(a)
	_help.text = "\n".join([
		"%s %s %s %s move, %s sprint, %s walk slowly, %s jump or swim up, %s dive" % ["move_forward", "move_left", "move_back", "move_right", "sprint", "walk", "jump", "dive"].map(k),
		"%s use or take, %s second action, %s put down, %s lantern" % ["interact", "interact_alt", "drop", "lantern"].map(k),
		"%s pack, %s journal, %s map, %s recipe book, scroll to zoom the camera" % ["inventory", "journal", "map", "recipes"].map(k),
		"Left mouse strikes, right mouse dodges"])


func _open(c: Control) -> void:
	close_settings()
	_main.visible = false
	_side = c
	c.connect("closed", close_settings)
	_host.add_child(c)


func _open_settings() -> void:
	_open(SettingsPanel.new())


func open_saves() -> void:
	var p := SavesPanel.new(true)
	p.save_chosen.connect(func(s: int) -> void: save_to.emit(s))
	p.load_chosen.connect(func(s: int) -> void: load_from.emit(s))
	_open(p)


func close_settings() -> void:
	if _side:
		_side.queue_free()
		_side = null
	_main.visible = true
