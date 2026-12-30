class_name PauseMenu
extends CanvasLayer

signal resume_requested
signal save_requested
signal quit_requested

var _main := PanelContainer.new()
var _settings: SettingsPanel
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
	v.add_child(UiKit.button("Settings", _open_settings))
	v.add_child(UiKit.button("Save and quit to menu", func() -> void: quit_requested.emit()))
	v.add_child(UiKit.label("Move WASD, Shift sprint, Alt walk, Space jump or swim up\nCtrl dive, F lantern, M map, scroll to zoom the camera\nE use or take, R second action, G put down, Tab pack, B recipe book", 18, UiKit.DIM))


func _open_settings() -> void:
	_main.visible = false
	_settings = SettingsPanel.new()
	_settings.closed.connect(close_settings)
	_host.add_child(_settings)


func close_settings() -> void:
	if _settings:
		_settings.queue_free()
		_settings = null
	_main.visible = true
