extends Node
## Autoload. User settings, input bindings and graphics presets.

signal changed

const PATH := "user://settings.cfg"
const DEFAULTS := {
	fullscreen = true, vsync = true, preset = 2, hold_frames = true, frame_target = 60, render_scale = 1.0, view_distance = 1.0, fov = 70.0, brightness = 1.0,
	mouse_sensitivity = 1.0, invert_y = false, master_volume = 0.8, music_volume = 0.6, ambience_volume = 0.9, effects_volume = 0.9, show_fps = false, show_goal = true, autosave = true,
}
const QUALITY_NAMES: Array[String] = ["Very low", "Low", "Medium", "High"]
## Per preset: grass amount, grass range, near-tree distance, shadow distance, cascades and map size, ssao, volumetric fog, msaa
const QUALITY: Array[Dictionary] = [
	{grass = 0.2, grass_range = 36.0, trees = 44.0, shadows = 50.0, cascades = 2, shadow_map = 1024, ssao = false, volumetric = false, msaa = Viewport.MSAA_DISABLED, detail = 3.0},
	{grass = 0.45, grass_range = 50.0, trees = 60.0, shadows = 80.0, cascades = 2, shadow_map = 2048, ssao = false, volumetric = false, msaa = Viewport.MSAA_DISABLED, detail = 1.8},
	{grass = 0.8, grass_range = 70.0, trees = 76.0, shadows = 120.0, cascades = 4, shadow_map = 3072, ssao = true, volumetric = false, msaa = Viewport.MSAA_DISABLED},
	{grass = 1.2, grass_range = 88.0, trees = 140.0, shadows = 220.0, cascades = 4, shadow_map = 4096, ssao = true, volumetric = true, msaa = Viewport.MSAA_2X},
]
const KEYS := {
	move_forward = [KEY_W, KEY_UP], move_back = [KEY_S, KEY_DOWN], move_left = [KEY_A, KEY_LEFT], move_right = [KEY_D, KEY_RIGHT],
	jump = [KEY_SPACE], sprint = [KEY_SHIFT], walk = [KEY_ALT], dive = [KEY_CTRL, KEY_C], interact = [KEY_E], lantern = [KEY_F],
	interact_alt = [KEY_R], inventory = [KEY_TAB, KEY_I], drop = [KEY_G], recipes = [KEY_B], journal = [KEY_J], build = [KEY_N],
	map = [KEY_M], pause = [KEY_ESCAPE], debug_info = [KEY_F3],
}

## Actions the player may bind to other keys, with their names in the settings.
const REBIND := {
	move_forward = "Walk forward", move_back = "Walk back", move_left = "Walk left", move_right = "Walk right", jump = "Jump, swim up", sprint = "Sprint", walk = "Walk slowly", dive = "Dive",
	interact = "Use, take, talk", interact_alt = "Second action", drop = "Put down", lantern = "Lantern", inventory = "Pack", recipes = "Recipe book", journal = "Journal", map = "Map", build = "Build on your land",
}

var values := DEFAULTS.duplicate()
var binds: Dictionary[String, int] = {}      ## action -> physical key chosen by the player.
var keeper := FrameKeeper.new()
var _click := AudioStreamPlayer.new()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for action: String in KEYS:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
			_bind(action)
	var cfg := ConfigFile.new()
	if cfg.load(PATH) != OK:
		values.preset = _first_preset()
	else:
		if cfg.has_section_key("settings", "quality") and not cfg.has_section_key("settings", "preset"):   # Three levels before 0.4.0.
			values.preset = int(cfg.get_value("settings", "quality")) + 1
			cfg.set_value("settings", "preset", values.preset)
		for k: String in DEFAULTS:
			var v: Variant = cfg.get_value("settings", k, DEFAULTS[k])
			if typeof(v) == typeof(DEFAULTS[k]):
				values[k] = v
		for action: String in REBIND:
			if cfg.has_section_key("keys", action):
				binds[action] = int(cfg.get_value("keys", action))
				_bind(action)
	for bus: String in ["Music", "Ambience", "Effects"]:
		if AudioServer.get_bus_index(bus) < 0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, bus)
	add_child(keeper)
	_click.stream = load("res://assets/audio/ui_click.wav")
	_click.bus = "Effects"
	_click.volume_db = -8.0
	add_child(_click)
	get_tree().node_added.connect(_on_node)
	apply()


## Every button clicks, wherever it is made.
func _on_node(n: Node) -> void:
	if n is BaseButton:
		(n as BaseButton).pressed.connect(_click.play)


## A first guess for a new computer. The player can change it at any time.
func _first_preset() -> int:
	match RenderingServer.get_video_adapter_type():
		RenderingDevice.DEVICE_TYPE_DISCRETE_GPU: return 2
		RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU: return 1
	return 0


# ---------------------------------------------------------------- keys

func _bind(action: String) -> void:
	InputMap.action_erase_events(action)
	for k: int in [binds[action]] if binds.has(action) else KEYS[action]:
		var e := InputEventKey.new()
		e.physical_keycode = k as Key
		InputMap.action_add_event(action, e)


## Gives an action another key. Whoever had that key before gets the old one, so nothing is left without a key.
func rebind(action: String, key: int) -> void:
	var old := key_of(action)
	for other: String in REBIND:
		if other != action and InputMap.action_get_events(other).any(func(e: InputEvent) -> bool: return e is InputEventKey and e.physical_keycode == key):
			binds[other] = old
			_bind(other)
	binds[action] = key
	_bind(action)
	save()
	changed.emit()


func reset_keys() -> void:
	binds.clear()
	for action: String in REBIND:
		_bind(action)
	save()
	changed.emit()


func key_of(action: String) -> int:
	return binds[action] if binds.has(action) else KEYS[action][0]


## Name of the key as printed on the player's keyboard.
func key_name(action: String) -> String:
	var k := key_of(action) as Key
	if DisplayServer.get_name() != "headless":
		var there := DisplayServer.keyboard_get_keycode_from_physical(k)
		if there != KEY_NONE:
			k = there
	return OS.get_keycode_string(k)


func get_value(key: String) -> Variant:
	return values[key]


func set_value(key: String, v: Variant) -> void:
	values[key] = v
	apply()
	save()


func preset() -> Dictionary:
	return QUALITY[clampi(values.preset, 0, QUALITY.size() - 1)]


func save() -> void:
	var cfg := ConfigFile.new()
	for k: String in values:
		cfg.set_value("settings", k, values[k])
	for a in binds:
		cfg.set_value("keys", a, binds[a])
	cfg.save(PATH)


func apply() -> void:
	if DisplayServer.get_name() != "headless" and not OS.get_cmdline_user_args().has("--windowed"):
		var mode := DisplayServer.WINDOW_MODE_FULLSCREEN if values.fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
		if DisplayServer.window_get_mode() != mode:
			DisplayServer.window_set_mode(mode)
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if values.vsync else DisplayServer.VSYNC_DISABLED)
	var vp := get_viewport()
	if not values.hold_frames:
		keeper.factor = 1.0
	apply_scale()
	vp.mesh_lod_threshold = preset().get("detail", 1.0)
	vp.msaa_3d = preset().msaa
	RenderingServer.directional_shadow_atlas_set_size(preset().shadow_map, false)
	for b: Array in [["Master", "master_volume"], ["Music", "music_volume"], ["Ambience", "ambience_volume"], ["Effects", "effects_volume"]]:
		AudioServer.set_bus_volume_db(AudioServer.get_bus_index(b[0]), linear_to_db(maxf(values[b[1]], 0.0001)))
	changed.emit()


func apply_scale() -> void:
	var vp := get_viewport()
	var scale: float = clampf(values.render_scale * keeper.factor, 0.4, 1.0)
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if scale < 0.99 else Viewport.SCALING_3D_MODE_BILINEAR
	vp.scaling_3d_scale = scale
