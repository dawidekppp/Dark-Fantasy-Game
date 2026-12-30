extends Node
## Autoload. User settings, input bindings and graphics presets.

signal changed

const PATH := "user://settings.cfg"
const DEFAULTS := {
	fullscreen = true, vsync = true, quality = 1, render_scale = 1.0, view_distance = 1.0, fov = 70.0, brightness = 1.0,
	mouse_sensitivity = 1.0, invert_y = false, master_volume = 0.8, music_volume = 0.6, ambience_volume = 0.9, show_fps = false,
}
const QUALITY_NAMES: Array[String] = ["Low", "Medium", "High"]
## Per preset: grass amount, grass range, near-tree distance, shadow distance, cascades and map size, ssao, volumetric fog, msaa
const QUALITY: Array[Dictionary] = [
	{grass = 0.45, grass_range = 50.0, trees = 60.0, shadows = 80.0, cascades = 2, shadow_map = 2048, ssao = false, volumetric = false, msaa = Viewport.MSAA_DISABLED},
	{grass = 0.8, grass_range = 70.0, trees = 76.0, shadows = 120.0, cascades = 4, shadow_map = 3072, ssao = true, volumetric = false, msaa = Viewport.MSAA_DISABLED},
	{grass = 1.2, grass_range = 88.0, trees = 140.0, shadows = 220.0, cascades = 4, shadow_map = 4096, ssao = true, volumetric = true, msaa = Viewport.MSAA_2X},
]
const KEYS := {
	move_forward = [KEY_W, KEY_UP], move_back = [KEY_S, KEY_DOWN], move_left = [KEY_A, KEY_LEFT], move_right = [KEY_D, KEY_RIGHT],
	jump = [KEY_SPACE], sprint = [KEY_SHIFT], walk = [KEY_ALT], dive = [KEY_CTRL, KEY_C], interact = [KEY_E], lantern = [KEY_F],
	interact_alt = [KEY_R], inventory = [KEY_TAB, KEY_I], drop = [KEY_G], recipes = [KEY_B],
	map = [KEY_M], pause = [KEY_ESCAPE], debug_info = [KEY_F3],
}

var values := DEFAULTS.duplicate()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for action: String in KEYS:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
			for k: Key in KEYS[action]:
				var e := InputEventKey.new()
				e.physical_keycode = k
				InputMap.action_add_event(action, e)
	var cfg := ConfigFile.new()
	if cfg.load(PATH) == OK:
		for k: String in DEFAULTS:
			var v: Variant = cfg.get_value("settings", k, DEFAULTS[k])
			if typeof(v) == typeof(DEFAULTS[k]):
				values[k] = v
	for bus: String in ["Music", "Ambience"]:
		if AudioServer.get_bus_index(bus) < 0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, bus)
	apply()


func get_value(key: String) -> Variant:
	return values[key]


func set_value(key: String, v: Variant) -> void:
	values[key] = v
	apply()
	save()


func preset() -> Dictionary:
	return QUALITY[clampi(values.quality, 0, 2)]


func save() -> void:
	var cfg := ConfigFile.new()
	for k: String in values:
		cfg.set_value("settings", k, values[k])
	cfg.save(PATH)


func apply() -> void:
	if DisplayServer.get_name() != "headless" and not OS.get_cmdline_user_args().has("--windowed"):
		var mode := DisplayServer.WINDOW_MODE_FULLSCREEN if values.fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
		if DisplayServer.window_get_mode() != mode:
			DisplayServer.window_set_mode(mode)
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if values.vsync else DisplayServer.VSYNC_DISABLED)
	var vp := get_viewport()
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if values.render_scale < 0.99 else Viewport.SCALING_3D_MODE_BILINEAR
	vp.scaling_3d_scale = values.render_scale
	vp.msaa_3d = preset().msaa
	RenderingServer.directional_shadow_atlas_set_size(preset().shadow_map, false)
	for b: Array in [["Master", "master_volume"], ["Music", "music_volume"], ["Ambience", "ambience_volume"]]:
		AudioServer.set_bus_volume_db(AudioServer.get_bus_index(b[0]), linear_to_db(maxf(values[b[1]], 0.0001)))
	changed.emit()
