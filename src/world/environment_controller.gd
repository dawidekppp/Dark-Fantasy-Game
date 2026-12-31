class_name EnvironmentController
extends Node3D
## Time of day, weather and biome mood. Owns sun, moon, sky, fog and precipitation, and feeds the global shader values.

signal weather_changed(id: StringName)

const DAY_MINUTES := 24.0        ## Real minutes per in-game day.
## cloud 0..1, fog added density, rain 0..1, wind 0..1, dim = sunlight multiplier, storm 0..1, minutes = duration range
const WEATHER := {
	clear = {cloud = 0.22, fog = 0.0, rain = 0.0, wind = 0.28, dim = 1.0, storm = 0.0, title = "Clear"},
	cloudy = {cloud = 0.68, fog = 0.0002, rain = 0.0, wind = 0.4, dim = 0.62, storm = 0.05, title = "Overcast"},
	wind = {cloud = 0.5, fog = 0.0002, rain = 0.0, wind = 1.0, dim = 0.85, storm = 0.4, title = "High wind"},
	fog = {cloud = 0.6, fog = 0.011, rain = 0.0, wind = 0.1, dim = 0.5, storm = 0.0, title = "Fog"},
	rain = {cloud = 0.88, fog = 0.0016, rain = 0.5, wind = 0.5, dim = 0.42, storm = 0.2, title = "Rain"},
	drizzle = {cloud = 0.74, fog = 0.0024, rain = 0.24, wind = 0.18, dim = 0.6, storm = 0.0, title = "Drizzle"},
	mist = {cloud = 0.42, fog = 0.0048, rain = 0.0, wind = 0.12, dim = 0.78, storm = 0.0, title = "Mist"},
	dust = {cloud = 0.4, fog = 0.0085, rain = 0.0, wind = 1.15, dim = 0.7, storm = 0.3, title = "Dust storm"},
	storm = {cloud = 1.0, fog = 0.0032, rain = 1.0, wind = 1.2, dim = 0.22, storm = 1.0, title = "Storm"},
	snow = {cloud = 0.8, fog = 0.0028, rain = 0.5, wind = 0.3, dim = 0.55, storm = 0.1, title = "Snow"},
	snowstorm = {cloud = 1.0, fog = 0.017, rain = 1.0, wind = 1.35, dim = 0.32, storm = 0.9, title = "Snowstorm"},
}

## A strange sky laid over the weather: &"aurora", &"red", &"embers" or &"still" (see Happenings).
var omen: StringName = &""
var _omens := {aurora = 0.0, red = 0.0, embers = 0.0, still = 0.0}
var hour := 8.0
var day := 1
var weather: StringName = &"clear"
var frozen_time := false
var temperature := 12.0
var state := {cloud = 0.22, fog = 0.0, rain = 0.0, wind = 0.28, dim = 1.0, storm = 0.0}

var data: WorldData
var held: StringName = &""          ## Weather that keeps coming back in the land of this expedition.
var _next_change := 260.0
var _sun := DirectionalLight3D.new()
var _moon := DirectionalLight3D.new()
var _env := Environment.new()
var _sky_mat := ShaderMaterial.new()
var sheltered := false           ## Camera is under a roof: no rain or snow is drawn there.
var _rain: GPUParticles3D
var _splash: GPUParticles3D
var _ground := GPUParticlesCollisionHeightField3D.new()
var _snow: GPUParticles3D
var _mood := {fog = Color(0.5, 0.55, 0.6), density = 0.0006, height_fog = 0.0, tint = Color.WHITE, energy = 1.0, temp = 12.0}
var _mood_ready := false
var _wind_time := 0.0
var _wet := 0.0
var _snow_cover := 0.0
var _flash := 0.0
var _next_flash := 6.0
var _focus := Vector3.ZERO
var _underwater := false
var water_over := 0.0             ## Metres of water above the camera. Daylight fades with it, lamps do not.
var daylight := 1.0
var sun_direction := Vector3.UP
var _rng := RandomNumberGenerator.new()
var _glow_mats: Array[StandardMaterial3D] = []

signal thunder(delay: float)


func setup(world: WorldData) -> void:
	data = world
	_rng.randomize()
	_sky_mat.shader = load("res://shaders/sky.gdshader")
	_sky_mat.set_shader_parameter("noise_tex", load("res://assets/textures/noise_rgb.png"))
	var sky := Sky.new()
	sky.sky_material = _sky_mat
	sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	_env.background_mode = Environment.BG_SKY
	_env.sky = sky
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	_env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	_env.tonemap_mode = Environment.TONE_MAPPER_AGX
	_env.tonemap_exposure = 1.15
	_env.tonemap_agx_contrast = 1.15
	_env.fog_enabled = true
	_env.fog_aerial_perspective = 0.25
	_env.fog_sky_affect = 0.0
	_env.fog_sun_scatter = 0.12
	_env.glow_enabled = true
	_env.glow_intensity = 0.35
	_env.glow_bloom = 0.03
	_env.glow_hdr_threshold = 1.1
	_env.ssao_radius = 1.4
	_env.ssao_intensity = 1.5
	_env.adjustment_enabled = true
	_env.adjustment_saturation = 0.94
	_env.adjustment_contrast = 1.06
	_env.volumetric_fog_density = 0.0
	_env.volumetric_fog_length = 180.0
	_env.volumetric_fog_anisotropy = 0.55
	var we := WorldEnvironment.new()
	we.environment = _env
	add_child(we)
	for l: DirectionalLight3D in [_sun, _moon]:
		l.shadow_enabled = true
		l.shadow_caster_mask = 0xFFFFFFFF & ~ModelSpawner.INTERIOR_LAYER   # Roofs shade the furniture already.
		l.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
		l.directional_shadow_split_1 = 0.07
		l.directional_shadow_split_2 = 0.2
		l.directional_shadow_split_3 = 0.45
		l.directional_shadow_fade_start = 0.85
		l.shadow_normal_bias = 1.6
		l.shadow_bias = 0.05
		l.light_angular_distance = 0.5
		l.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
		add_child(l)
	_moon.light_color = Color(0.62, 0.74, 1.0)
	_rain = _particles(5200, 0.75, Vector2(0.014, 0.75), Vector3(0, -21, 0), Color(0.72, 0.78, 0.85, 0.24), false)
	_snow = _particles(5200, 5.0, Vector2(0.045, 0.045), Vector3(0, -2.4, 0), Color(0.93, 0.95, 1.0, 0.85), true)
	_setup_splashes()
	for n: String in ["glass", "window", "lamp_glow", "lantern_glow"]:
		_glow_mats.append(MaterialLibrary.get_material(n))
	Settings.changed.connect(_apply_quality)
	_apply_quality()


func _apply_quality() -> void:
	var q := Settings.preset()
	_env.tonemap_exposure = 1.15 * Settings.values.brightness
	_env.ssao_enabled = q.ssao
	_env.volumetric_fog_enabled = q.volumetric
	for l: DirectionalLight3D in [_sun, _moon]:
		l.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if q.cascades == 4 else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
		l.directional_shadow_split_1 = 0.07 if q.cascades == 4 else 0.22
		l.directional_shadow_blend_splits = q.volumetric
	_sun.directional_shadow_max_distance = q.shadows
	_moon.directional_shadow_max_distance = q.shadows * 0.7
	RenderingServer.global_shader_parameter_set("tree_mesh_distance", q.trees)


## Rain lands on roofs and ground: a height field around the camera stops the drops and each one leaves a small splash.
func _setup_splashes() -> void:
	_ground.size = Vector3(44, 40, 44)
	_ground.resolution = GPUParticlesCollisionHeightField3D.RESOLUTION_256
	_ground.update_mode = GPUParticlesCollisionHeightField3D.UPDATE_MODE_WHEN_MOVED
	_ground.follow_camera_enabled = true
	_ground.visible = false
	add_child(_ground)
	_splash = _particles(900, 0.22, Vector2(0.09, 0.05), Vector3(0, 0.25, 0), Color(0.8, 0.86, 0.9, 0.34), false)
	(_splash.draw_pass_1.material as StandardMaterial3D).albedo_texture = Effects.soft_dot()
	(_splash.process_material as ParticleProcessMaterial).emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_POINT
	_splash.emitting = true
	var pm := _rain.process_material as ParticleProcessMaterial
	pm.collision_mode = ParticleProcessMaterial.COLLISION_HIDE_ON_CONTACT
	pm.sub_emitter_mode = ParticleProcessMaterial.SUB_EMITTER_AT_COLLISION
	pm.sub_emitter_amount_at_collision = 1
	(_snow.process_material as ParticleProcessMaterial).collision_mode = ParticleProcessMaterial.COLLISION_HIDE_ON_CONTACT
	_rain.sub_emitter = _rain.get_path_to(_splash)


func _particles(amount: int, life: float, size: Vector2, velocity: Vector3, color: Color, flutter: bool) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(20, 6, 20)
	pm.direction = velocity.normalized()
	pm.spread = 3.0 if not flutter else 18.0
	pm.initial_velocity_min = velocity.length() * 0.85
	pm.initial_velocity_max = velocity.length() * 1.15
	pm.gravity = Vector3.ZERO
	if flutter:
		pm.turbulence_enabled = true
		pm.turbulence_noise_strength = 0.7
		pm.turbulence_noise_scale = 3.0
	var quad := QuadMesh.new()
	quad.size = size
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y if not flutter else BaseMaterial3D.BILLBOARD_ENABLED
	m.albedo_color = color
	quad.material = m
	p.process_material = pm
	p.draw_pass_1 = quad
	p.amount = amount
	p.lifetime = life
	p.preprocess = life
	p.visibility_aabb = AABB(Vector3(-30, -30, -30), Vector3(60, 60, 60))
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.emitting = false
	add_child(p)
	return p


func set_focus(camera_pos: Vector3, biome: BiomeDef, underwater: bool) -> void:
	_focus = camera_pos
	_underwater = underwater
	var k := 1.0 if not _mood_ready else 1.0 - exp(-get_process_delta_time() * 0.45)
	_mood_ready = true
	_mood.fog = _mood.fog.lerp(biome.fog_color, k)
	_mood.density = lerpf(_mood.density, biome.fog_density, k)
	_mood.height_fog = lerpf(_mood.height_fog, biome.height_fog, k)
	_mood.tint = _mood.tint.lerp(biome.light_tint, k)
	_mood.energy = lerpf(_mood.energy, biome.light_energy, k)
	_mood.temp = lerpf(_mood.temp, biome.temperature, k)
	_biome = biome

var _biome: BiomeDef


func is_night() -> bool:
	return hour < 5.6 or hour > 19.4


func clock_text() -> String:
	return "%02d:%02d" % [int(hour), int(fmod(hour, 1.0) * 60.0)]


func weather_title() -> String:
	return WEATHER[weather].title


func flash(strength: float) -> void:
	_flash = strength


## `instant` skips the transition (used when loading a save).
func set_weather(id: StringName, instant := false) -> void:
	weather = id
	_next_change = _rng.randf_range(150.0, 420.0)
	if instant:
		for k: String in state:
			state[k] = WEATHER[id][k]
		_update_precipitation(0.0)
		_wet = 1.0 if state.rain > 0.0 and temperature > 0.5 else 0.0
		_snow_cover = 1.0 if temperature < 0.5 else 0.0
	weather_changed.emit(id)


func _pick_weather() -> void:
	if _biome == null:
		return
	if held != &"" and weather != held and _rng.randf() < 0.85:
		set_weather(held)
		return
	var total := 0.0
	for k in _biome.weather:
		total += _biome.weather[k]
	var t := _rng.randf() * total
	for k in _biome.weather:
		t -= _biome.weather[k]
		if t <= 0.0:
			set_weather(k)
			return


func _process(delta: float) -> void:
	if data == null:
		return
	if not frozen_time:
		hour += delta / (DAY_MINUTES * 60.0) * 24.0
		if hour >= 24.0:
			hour -= 24.0
			day += 1
	_next_change -= delta
	if _next_change <= 0.0:
		_pick_weather()
	var target: Dictionary = WEATHER[weather]
	for k: String in state:
		state[k] = move_toward(state[k], target[k], delta * absf(target[k] - state[k]) * 0.16 + delta * 0.0004)
	_update_light(delta)
	_update_precipitation(delta)
	_wind_time += delta * (0.6 + state.wind) * (1.0 - _omens.still * 0.85)
	RenderingServer.global_shader_parameter_set("wind_time", _wind_time)
	RenderingServer.global_shader_parameter_set("wind_strength", state.wind * (1.0 - _omens.still * 0.9))
	RenderingServer.global_shader_parameter_set("storminess", state.storm)
	RenderingServer.global_shader_parameter_set("wetness", _wet)
	RenderingServer.global_shader_parameter_set("snow_cover", _snow_cover)
	RenderingServer.global_shader_parameter_set("focus_position", _focus)


func _update_light(delta: float) -> void:
	var a := (hour - 6.0) / 24.0 * TAU
	var sun_dir := Vector3(cos(a), sin(a) * 0.86, sin(a) * 0.5 + 0.12).normalized()
	var moon_dir := Vector3(-cos(a), -sin(a) * 0.8, 0.42).normalized()
	var e := sun_dir.y
	var daylight := lerpf(smoothstep(-0.12, 0.28, e), smoothstep(-0.34, 0.2, e), 0.35)   # Light lingers after the sun has set.
	self.daylight = daylight
	sun_direction = sun_dir if sun_dir.y > 0.0 else moon_dir
	var sunk := exp(-water_over * 0.055)
	var dusk := smoothstep(-0.22, 0.02, e) * smoothstep(0.42, 0.06, e)
	var night := 1.0 - smoothstep(-0.2, 0.04, e)
	_sun.look_at_from_position(Vector3.ZERO, -sun_dir, Vector3.UP if absf(e) < 0.98 else Vector3.RIGHT)
	_moon.look_at_from_position(Vector3.ZERO, -moon_dir, Vector3.UP if absf(moon_dir.y) < 0.98 else Vector3.RIGHT)
	_sun.light_color = Color(1.0, 0.60, 0.36).lerp(Color(1.0, 0.94, 0.85), smoothstep(0.0, 0.42, e)) * _mood.tint
	_sun.light_energy = 2.1 * smoothstep(-0.02, 0.14, e) * state.dim * _mood.energy * sunk
	_sun.visible = _sun.light_energy > 0.01
	_moon.light_energy = 0.52 * night * smoothstep(0.0, 0.2, moon_dir.y) * lerpf(0.25, 1.0, state.dim) * sunk
	_moon.visible = _moon.light_energy > 0.005 and not _sun.visible
	_flash = move_toward(_flash, 0.0, delta * 5.0)
	if state.storm > 0.75 and state.rain > 0.5 and temperature > 0.0:
		_next_flash -= delta
		if _next_flash <= 0.0:
			_next_flash = _rng.randf_range(4.0, 15.0)
			_flash = _rng.randf_range(0.6, 1.2)
			thunder.emit(_rng.randf_range(0.4, 3.0))
	for k: String in _omens:
		_omens[k] = move_toward(_omens[k], 1.0 if String(omen) == k else 0.0, delta * 0.12)
	var red: float = _omens.red * night
	_moon.light_color = Color(0.62, 0.74, 1.0).lerp(Color(0.95, 0.50, 0.40), red)
	_sun.light_color = _sun.light_color.lerp(Color(1.0, 0.52, 0.28), _omens.embers * 0.6)
	var grey: float = clampf(state.cloud * 1.15 - 0.2, 0.0, 1.0)
	var zenith := Color(0.035, 0.05, 0.085).lerp(Color(0.24, 0.38, 0.56), daylight).lerp(Color(0.26, 0.27, 0.40), dusk * 0.55)
	zenith = zenith.lerp(Color(0.40, 0.43, 0.46) * lerpf(0.14, 0.92, daylight), grey * 0.8)
	var horizon := Color(0.075, 0.10, 0.145).lerp(Color(0.62, 0.69, 0.74), daylight).lerp(Color(0.66, 0.44, 0.33), dusk * 0.75 * (1.0 - grey * 0.7))
	horizon = horizon.lerp(Color(0.52, 0.55, 0.57) * lerpf(0.17, 1.0, daylight), grey * 0.6)
	horizon = horizon.lerp(Color(0.20, 0.035, 0.03), red * 0.85).lerp(Color(0.52, 0.24, 0.12) * lerpf(0.4, 1.0, daylight), _omens.embers * 0.65)
	zenith = zenith.lerp(Color(0.085, 0.015, 0.03), red * 0.8).lerp(Color(0.24, 0.13, 0.11) * lerpf(0.3, 1.0, daylight), _omens.embers * 0.6)
	var haze := (_mood.fog as Color) * lerpf(0.16, 1.06, daylight)
	haze = haze.lerp(horizon, 0.42)
	haze.a = 1.0
	var density: float = _mood.density + state.fog + _omens.still * 0.0022
	_sky_mat.set_shader_parameter("zenith", zenith)
	_sky_mat.set_shader_parameter("horizon", horizon)
	_sky_mat.set_shader_parameter("glow", Color(1.0, 0.52, 0.26).lerp(Color(1.0, 0.9, 0.74), smoothstep(0.1, 0.5, e)))
	_sky_mat.set_shader_parameter("glow_amount", smoothstep(-0.2, 0.05, e) * (1.0 - grey * 0.75))
	_sky_mat.set_shader_parameter("sun_dir", sun_dir)
	_sky_mat.set_shader_parameter("moon_dir", moon_dir)
	_sky_mat.set_shader_parameter("stars", night)
	_sky_mat.set_shader_parameter("coverage", state.cloud)
	_sky_mat.set_shader_parameter("cloud_time", _wind_time * 1.6)
	_sky_mat.set_shader_parameter("flash", _flash)
	_sky_mat.set_shader_parameter("aurora", night * (1.0 - grey) * maxf(clampf((2.0 - _mood.temp) / 8.0, 0.0, 1.0), _omens.aurora * 1.8) * (1.0 - _omens.red))
	_sky_mat.set_shader_parameter("haze", clampf((density - 0.0012) * 95.0, 0.0, 0.96))
	_sky_mat.set_shader_parameter("haze_color", haze)
	_sky_mat.set_shader_parameter("cloud_lit", Color(0.17, 0.20, 0.26).lerp(Color(0.90, 0.90, 0.89), daylight).lerp(Color(0.95, 0.62, 0.45), dusk * 0.6) * lerpf(1.0, 0.72, grey))
	_sky_mat.set_shader_parameter("cloud_dark", Color(0.055, 0.065, 0.09).lerp(Color(0.45, 0.48, 0.52), daylight).lerp(Color(0.36, 0.27, 0.31), dusk * 0.6) * lerpf(1.0, 0.66, grey))
	# Half from the sky picture, half an even fill, so the ground under dense trees stays readable by day.
	_env.ambient_light_color = horizon.lerp(zenith, 0.35) + Color(0.055, 0.075, 0.105) * (1.0 - daylight)
	_env.ambient_light_sky_contribution = 0.5
	# Dense woods take sunlight away; the eye gets used to that, so the fill grows instead.
	_env.ambient_light_energy = lerpf(2.6, 3.0, daylight) * (1.0 + (1.0 - _mood.energy) * 2.0 * daylight)
	_env.ambient_light_energy *= lerpf(0.10, 1.0, sunk)
	if _underwater:
		_env.fog_density = 0.0   # UnderwaterView draws the haze of the water.
		_env.fog_height_density = 0.0
		_env.fog_sky_affect = 0.0
	else:
		_env.fog_light_color = haze
		_env.fog_light_energy = 1.0 + _flash * 0.6
		_env.fog_density = density
		_env.fog_height = 7.0
		var dawn := smoothstep(3.5, 5.8, hour) * smoothstep(9.2, 6.6, hour)   # Mist lies in the hollows until the sun has climbed.
		_env.fog_height_density = (_mood.height_fog + dawn * 0.012 * (1.0 - state.wind * 0.6)) * (0.5 + night * 0.4 + dawn * 0.8 + clampf(state.fog * 60.0, 0.0, 0.6))
		_env.fog_sky_affect = 0.0
	_env.volumetric_fog_density = clampf(density * 1.6, 0.0015, 0.02) if not _underwater else 0.0
	_env.volumetric_fog_albedo = Color(0.9, 0.92, 0.95)
	var lamps := smoothstep(0.12, -0.06, e)
	lamps = maxf(lamps, smoothstep(0.5, 0.25, state.dim) * 0.6)
	_glow_mats[0].emission_energy_multiplier = lamps * 0.45 * (0.25 if sheltered else 1.0)   # Panes; from inside they stay dark.
	_glow_mats[1].emission_energy_multiplier = lamps * 1.7
	_glow_mats[2].emission_energy_multiplier = lamps * 6.0
	Rooms.set_daylight(daylight * lerpf(0.45, 1.0, state.dim))
	for l: Light3D in get_tree().get_nodes_in_group("night_lights"):
		l.light_energy = l.get_meta("energy") * lamps
		l.visible = lamps > 0.02


func _update_precipitation(delta: float) -> void:
	temperature = _mood.temp - 6.0 * (1.0 - smoothstep(4.0, 13.0, hour) * smoothstep(23.0, 16.0, hour)) - maxf(_focus.y - 120.0, 0.0) * 0.035
	var cold := temperature < 0.5
	_rain.global_position = _focus + Vector3(0, 9, 0)
	_snow.global_position = _focus + Vector3(0, 5, 0)
	var amount: float = state.rain
	_rain.emitting = amount > 0.05 and not cold and not _underwater and not sheltered
	_snow.emitting = amount > 0.05 and cold and not _underwater and not sheltered
	_ground.visible = amount > 0.05 and not _underwater and Settings.preset().ssao
	_ground.global_position = Vector3(_focus.x, _focus.y, _focus.z)
	_splash.global_position = _focus
	_rain.amount_ratio = clampf(amount, 0.05, 1.0)
	_snow.amount_ratio = clampf(amount, 0.05, 1.0)
	_rain.visible = not _underwater and not sheltered
	_snow.visible = not sheltered
	var wind: Vector3 = Vector3(0.8, 0, 0.6) * state.wind
	Effects.set_wind(wind)
	(_rain.process_material as ParticleProcessMaterial).direction = (Vector3.DOWN * 21.0 + wind * 6.0).normalized()
	(_snow.process_material as ParticleProcessMaterial).gravity = wind * 5.5
	var raining := amount > 0.05 and not cold
	_wet = move_toward(_wet, 1.0 if raining else 0.0, delta * (0.05 if raining else 0.012))
	_snow_cover = move_toward(_snow_cover, 1.0 if cold else 0.0, delta * 0.15)
