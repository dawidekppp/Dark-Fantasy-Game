class_name World
extends Node3D
## Game scene, used twice: for the permanent home and for an expedition (Session.place says which).
## Generates the land on a thread, wires the systems together, handles saving, pausing and respawn.

const AUTOSAVE_SECONDS := 180.0

var data: WorldData
var changes := WorldChanges.new()
var terrain := TerrainStreamer.new()
var vegetation := VegetationStreamer.new()
var water := WaterSystem.new()
var places := PoiStreamer.new()
var env := EnvironmentController.new()
var player := Player.new()
var rig := CameraRig.new()
var hud := Hud.new()
var world_map := WorldMap.new()
var pause_menu := PauseMenu.new()
var ambience := Ambience.new()
var soundscape := Soundscape.new()
var creatures := Ecosystem.new()
var townsfolk := Townsfolk.new()
var combat_view := CombatView.new()
var gameplay := Gameplay.new()
var air := AirParticles.new()
var below := UnderwaterView.new()
var ocean: Ocean                   ## Only on an expedition: every such land has a sea.
var away: ExpeditionRun            ## Only on an expedition.
var at_home := true
var ready_to_play := false
var playtime := 0.0

var _loading := LoadingScreen.new()
var _thread := Thread.new()
var _biome := -1
var _biome_timer := 0.0
var _slow_timer := 0.0
var _autosave := AUTOSAVE_SECONDS
var _debug := false
var _dying := false
var _picture: Image                ## Last view, stored beside the save.
var _markers: Array[Dictionary] = []
var _seen_biomes := {}


func _ready() -> void:
	add_child(_loading)
	at_home = Session.place.is_empty()
	var s := Session.world_seed
	var to := Session.place
	Biomes.use(String(to.get("kind", "")))
	_thread.start(func() -> Array:
		var tell := func(f: float, m: String) -> void: _loading.report.call_deferred(f * 0.55, m)
		var w: WorldData = HomeGenerator.new().generate(s, tell) if to.is_empty() else (load("res://src/expedition/expedition_generator.gd") as GDScript).new().generate(to, tell)
		return [w, MapPainter.paint(w, 1024)])
	while _thread.is_alive():
		await get_tree().process_frame
	var result: Array = _thread.wait_to_finish()
	data = result[0]
	await _build(result[1])


func _build(map_image: Image) -> void:
	JobQueue.hurry = true
	get_viewport().disable_3d = true   # Nothing is visible behind the loading screen yet.
	print_verbose("[world] generated at %d ms" % Time.get_ticks_msec())
	_loading.report(0.6, "Growing the forests")
	await get_tree().process_frame
	var tex := data.build_textures()
	var save := Session.save_data
	var here: Dictionary = save.get("home" if at_home else "expedition", {})
	changes.from_dict(here.get("changes", {}))
	for n: Node in [env, terrain, vegetation, water, places, player, rig, hud, world_map, pause_menu, ambience, soundscape, air, below, gameplay, creatures, combat_view]:
		add_child(n)
	if at_home:
		add_child(townsfolk)
	else:
		away = ExpeditionRun.new()
		add_child(away)
		away.setup(self)
	env.setup(data)
	below.setup(self)
	terrain.setup(data, _terrain_material(tex))
	vegetation.setup(data, changes)
	water.setup(data, tex[1])
	places.setup(data)
	player.setup(data, rig)
	player.add_to_group("player")
	rig.setup(player)
	gameplay.setup(self)
	world_map.setup(data, map_image, gameplay.chart, places)
	world_map.closed.connect(toggle_map)
	creatures.setup(data, player, env)
	player.combat.eco = creatures
	if not at_home:
		creatures.giants = Giants.new()
		creatures.add_child(creatures.giants)
		creatures.giants.setup(self)
	if at_home:
		townsfolk.setup(self)
	combat_view.setup(self)
	if not at_home:
		ocean = Ocean.new()
		add_child(ocean)
		ocean.setup(self)
	var insects := Swarms.new()
	add_child(insects)
	insects.setup(self)
	places.discovered.connect(_on_discovered)
	player.died.connect(_on_died)
	soundscape.setup(self)
	player.footstep.connect(ambience.step)
	env.thunder.connect(ambience.thunder)
	pause_menu.resume_requested.connect(set_paused.bind(false))
	pause_menu.save_requested.connect(func() -> void: save_game(true))
	pause_menu.save_to.connect(func(slot: int) -> void:
		Session.slot = slot
		save_game(true))
	pause_menu.load_from.connect(func(slot: int) -> void:
		get_tree().paused = false
		Session.load_slot(slot))
	pause_menu.quit_requested.connect(func() -> void:
		save_game(false)
		Session.to_menu())
	Settings.changed.connect(_apply_settings)
	_apply_settings()
	env.frozen_time = true
	player.controls_enabled = false
	player.set_physics_process(false)
	if save.is_empty():
		_to_spawn()
		gameplay.start_new()
	else:
		_restore(save)
	if creatures.giants:
		creatures.giants.begin()
	rig.snap()
	_focus_all()
	print_verbose("[world] systems built at %d ms" % Time.get_ticks_msec())
	await wait_until_settled(func(f: float) -> void: _loading.report(0.62 + f * 0.38, "Waking the wilderness"))
	JobQueue.hurry = false
	get_viewport().disable_3d = false
	for i in 8:   # Let the first frames compile their shaders behind the loading screen.
		await get_tree().process_frame
	player.set_physics_process(true)
	player.controls_enabled = true
	_loading.dismiss()
	env.frozen_time = false
	ready_to_play = true
	if not OS.get_cmdline_user_args().has("--no-capture"):
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_welcome(save.is_empty())
	Session.arriving = false
	Session.report = {}
	save_game(false)


# ---------------------------------------------------------------- what differs between home and an expedition

func _to_spawn() -> void:
	if at_home:
		var back := Session.arriving
		player.teleport(HomeYard.sign_point(data) if back else HomeYard.spawn_point(data), data.settlement_rot + PI)
		rig.yaw = data.settlement_rot
	else:
		player.teleport(away.spawn_point(), away.spawn_yaw())
		rig.yaw = away.spawn_yaw() + PI


func _welcome(first: bool) -> void:
	if at_home:
		ExpeditionRun.unload(gameplay, Session.report)
	if not at_home:
		away.welcome()
	elif first:
		hud.announce("Your land", "One small shop, and nobody for miles")
	elif Session.report.get("fell", false):
		hud.toast("You wake at home. Somebody brought you back, but not everything you carried.")
		gameplay.ui.open_homecoming(Session.report)
	elif Session.arriving:
		if Session.report.has("haul"):
			gameplay.ui.open_homecoming(Session.report)
		else:
			hud.toast(Session.report.get("text", "Home again. Everything stands as you left it."))


## Waits until terrain, vegetation and collision exist around the current focus.
func wait_until_settled(progress := Callable()) -> void:
	var start_t := terrain._pending.size() + vegetation._pending.size()
	for i in 6000:
		await get_tree().process_frame
		var left := terrain._pending.size() + vegetation._pending.size()
		start_t = maxi(start_t, left)
		if progress.is_valid() and start_t > 0:
			progress.call(1.0 - float(left) / start_t)
		if i > 12 and terrain.is_settled() and vegetation.is_settled() and places.is_settled() and (not at_home or gameplay.property.is_settled()) and terrain.has_ground_at(player.global_position):
			return


func _terrain_material(tex: Array[ImageTexture]) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/terrain.gdshader")
	m.set_shader_parameter("ground_albedo", load("res://assets/textures/ground_albedo.png"))
	m.set_shader_parameter("ground_normal", load("res://assets/textures/ground_normal.png"))
	m.set_shader_parameter("noise_tex", load("res://assets/textures/noise_rgb.png"))
	m.set_shader_parameter("biome_a", tex[0])
	m.set_shader_parameter("biome_b", tex[1])
	m.set_shader_parameter("aux_map", tex[2])
	m.set_shader_parameter("road_map", tex[3])
	m.set_shader_parameter("settlement", Vector2(data.settlement.x, data.settlement.z))
	if at_home:   # The meadow turns into a worn yard as the property grows.
		var wear := func() -> void: m.set_shader_parameter("trodden", clampf(gameplay.property.built_count() / 9.0, 0.0, 1.0))
		gameplay.property.changed.connect(wear)
		wear.call()
	var layers: Array[Vector4] = []
	var tints := PackedColorArray()
	for b in Biomes.all():
		layers.append(Vector4(b.ground_primary, b.ground_secondary, b.secondary_amount, b.ground_accent))
		tints.append(b.ground_tint)
	m.set_shader_parameter("biome_layers", layers)
	m.set_shader_parameter("biome_tint", tints)
	return m


func _apply_settings() -> void:
	var q := Settings.preset()
	vegetation.grass_amount = q.grass
	vegetation.grass_range = q.grass_range
	vegetation.tree_distance = q.trees
	vegetation.tree_range = 1900.0 * Settings.get_value("view_distance")
	terrain.split_factor = 1.35 * Settings.get_value("view_distance")


func _focus_all() -> void:
	var p := player.global_position
	terrain.set_focus(p)
	vegetation.set_focus(p)
	water.set_focus(p)
	places.set_focus(p)
	var cam := rig.camera.global_position
	var under := below.look(cam)
	player.swell = below.wave_at(player.global_position.x, player.global_position.z)
	env.sheltered = not Rooms.at(cam).is_empty() or (at_home and (gameplay.shop.is_inside(cam) or gameplay.sites.under_glass(cam)))
	env.set_focus(cam, Biomes.of(maxi(_biome, 0)), under)
	var room := Rooms.at(p + Vector3(0, 1.0, 0))
	var in_shop := at_home and gameplay.shop.is_inside(p)
	rig.indoors = in_shop or not room.is_empty()
	ambience.room = room.get("kind", &"home" if in_shop else &"")
	air.update(cam, _biome, env)


func _process(delta: float) -> void:
	if data == null or not player.is_inside_tree():
		return
	_focus_all()
	if not ready_to_play:
		_biome = data.biome_at(player.global_position.x, player.global_position.z)
		return
	playtime += delta
	_track_biome(delta)
	_slow_timer -= delta
	var p := player.global_position
	if _slow_timer <= 0.0:
		_slow_timer = 0.5
		world_map.reveal(p)
		_mark_compass(p)
		ambience.threat = creatures.creatures.any(func(c: Creature) -> bool: return is_instance_valid(c) and not c.dead and c.brain.target == player and c.def.damage > 0.0)
		ambience.town = gameplay.property.bustle(p) if at_home and townsfolk.danger == null else 0.0
		if player.in_current:
			hud.toast("The open sea drags you back towards land.")
	var riv := data.river_at(p.x, p.z)
	var coast := clampf(1.0 - absf(p.y) / 22.0, 0.0, 1.0) * (1.0 if _biome in [WorldData.Biome.COAST, WorldData.Biome.OCEAN] else 0.0)
	ambience.open_sea = smoothstep(-3.0, -14.0, data.height_at(p.x, p.z))
	ambience.hush = env.omen == &"still"
	soundscape.update(delta, p, _biome, ambience.room == &"cave")
	ambience.update(delta, env, Biomes.of(_biome).ambience, coast, smoothstep(55.0, 5.0, riv.x), p.y, player.underwater)
	ambience.depth = env.water_over
	hud.update_state(player, rig.yaw, env, _markers, _debug_text())
	_autosave -= delta
	if _autosave <= 0.0 and Settings.get_value("autosave"):
		_take_picture()
		save_game(false)


func _mark_compass(p: Vector3) -> void:
	_markers.clear()
	for poi in data.pois:
		var v := Vector2(poi.x - p.x, poi.z - p.z)
		if poi.type in WildPlaces.SECRET and not gameplay.chart.knows(poi.id):
			continue
		if poi.type != "lode" and v.length() < 350.0 and not gameplay.chart.knows(poi.id) and Gear.carried(gameplay, &"surveyors_compass"):
			_markers.append({angle = atan2(v.x, -v.y), color = Color(0.45, 0.8, 0.75, 0.8), icon = "ruin"})
		if poi.type in ["settlement", "arrival"] or (gameplay.chart.knows(poi.id) and (v.length() < 1200.0 or poi.id == "heart")):
			_markers.append({angle = atan2(v.x, -v.y), color = UiKit.GOLD if poi.type in ["settlement", "arrival"] else (UiKit.BONE if places.found.has(poi.id) else Color(UiKit.BONE, 0.45)), icon = PlaceInfo.icon(poi.type) if v.length() > 45.0 or poi.type in ["settlement", "arrival"] else ""})
	var goal := gameplay.chart.goal()
	hud.goal = ""
	if goal != Vector2.INF:
		var v := goal - Vector2(p.x, p.z)
		_markers.append({angle = atan2(v.x, -v.y), color = Color(0.92, 0.36, 0.22), icon = "", goal = true})
		hud.goal = "%s   %s" % [gameplay.chart.goal_name(), PlaceInfo.distance_text(v.length())]
	hud.task = gameplay.goals.line() if Settings.get_value("show_goal") else ""


## Names a region once the player has clearly entered it.
func _track_biome(delta: float) -> void:
	if player.biome == _biome:
		_biome_timer = 0.0
		return
	_biome_timer += delta
	if _biome_timer > 1.5:
		_biome_timer = 0.0
		_biome = player.biome
		if not _seen_biomes.has(_biome):
			_seen_biomes[_biome] = true
			var b := Biomes.of(_biome)
			hud.announce(b.title, b.description)


func _debug_text() -> String:
	var t := ""
	if Settings.get_value("show_fps") or _debug:
		t = "%d fps" % Engine.get_frames_per_second()
	if _debug:
		var p := player.global_position
		t += "\n%.0f, %.0f, %.0f   seed %d\n%s   weather %s\nterrain patches %d   chunks %d   draw calls %d" % [p.x, p.y, p.z, data.world_seed, Biomes.of(_biome).title, env.weather,
			terrain.loaded_count(), vegetation.loaded_count(), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)]
	return t


func _unhandled_input(event: InputEvent) -> void:
	if not ready_to_play or _dying:
		return
	if event.is_action_pressed("pause"):
		if world_map.visible:
			toggle_map()
		else:
			set_paused(true)
	elif event.is_action_pressed("map"):
		toggle_map()
	elif event.is_action_pressed("debug_info"):
		_debug = not _debug


func toggle_map() -> void:
	if world_map.visible:
		world_map.visible = false
		player.controls_enabled = true
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	else:
		world_map.open(player.global_position, player.facing())
		player.controls_enabled = false
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func set_paused(on: bool) -> void:
	pause_menu.close_settings()
	if on:
		_take_picture()   # Before the menu covers the view.
	pause_menu.info.text = "Day %d, %s. Seed %d. %.1f%% of the map explored." % [env.day, env.clock_text(), data.world_seed, world_map.explored_fraction() * 100.0]
	pause_menu.visible = on
	get_tree().paused = on
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if on else Input.MOUSE_MODE_CAPTURED


func _on_discovered(poi: Dictionary) -> void:
	if not ready_to_play:
		return
	ambience.chime()
	hud.announce(poi.name, "Home" if poi.type == "settlement" else "Discovered")


func _on_died(reason: String) -> void:
	if _dying:
		return
	_dying = true
	player.controls_enabled = false
	await hud.fade(1.0, 1.4, reason)
	player.set_physics_process(false)
	player.seat = null
	if not at_home:
		away.on_died()
		return
	Session.arriving = false
	_to_spawn()
	var healer := gameplay.property.has("infirmary")
	player.revive(100.0 if healer else 60.0)
	gameplay.tonics.active.clear()   # Venom does not follow anybody home.
	creatures.clear()
	rig.snap()
	var hour := env.hour + (3.0 if healer else 7.0)
	if hour >= 24.0:
		env.day += 1
	env.hour = fmod(hour, 24.0)
	_focus_all()
	JobQueue.hurry = true
	await wait_until_settled()
	JobQueue.hurry = false
	player.set_physics_process(true)
	await hud.fade(0.0, 1.2, "")
	player.controls_enabled = true
	_dying = false
	hud.toast("The healer has already dressed your wounds." if healer else "Someone dragged you home. Hours have passed.")


# ---------------------------------------------------------------- saving

func snapshot() -> Dictionary:
	var p := player.global_position
	var d := {
		seed = Session.world_seed, playtime = playtime, day = env.day, hour = env.hour, weather = String(env.weather), place = Session.place,
		carried = gameplay.carried_to_dict(), home = Session.save_data.get("home", {}),
	}
	d.carried.vitals = {health = player.health, stamina = player.stamina, breath = player.breath, lantern = player.lantern_on}
	d.carried.biomes = _seen_biomes.keys()
	var here := {
		at = {x = p.x, y = p.y, z = p.z, yaw = player.facing(), cam_yaw = rig.yaw, cam_pitch = rig.pitch}, found = places.found.keys(),
		explored = Marshalls.raw_to_base64(world_map.explored.compress(FileAccess.COMPRESSION_DEFLATE)), changes = changes.to_dict(), creatures = creatures.to_dict(), land = gameplay.land_to_dict(),
	}
	if at_home:
		here.merge(gameplay.home_to_dict())
		d.home = here
	else:
		here.run = away.to_dict()
		here.ocean = ocean.to_dict()
		d.expedition = here
	return d


func _take_picture() -> void:
	if DisplayServer.get_name() != "headless" and not get_viewport().disable_3d:
		_picture = get_viewport().get_texture().get_image()
		_picture.resize(384, 216, Image.INTERPOLATE_BILINEAR)


func save_game(tell: bool) -> void:
	_autosave = AUTOSAVE_SECONDS
	if _dying:
		return
	var err := SaveManager.write(Session.slot, snapshot())
	if err != OK:
		hud.toast("Saving failed: %s" % error_string(err))
	elif _picture:
		SaveManager.write_picture(Session.slot, _picture)
	if err == OK and tell:
		pause_menu.info.text = "Saved to slot %d." % (Session.slot + 1)


func _restore(s: Dictionary) -> void:
	var here: Dictionary = s.get("home" if at_home else "expedition", {})
	var carried: Dictionary = s.carried
	playtime = s.playtime
	env.day = int(s.day)
	env.hour = s.hour
	env.set_weather(StringName(s.weather), true)
	for b: float in carried.get("biomes", []):
		_seen_biomes[int(b)] = true
	creatures.from_dict(here.get("creatures", {}))
	gameplay.carried_from_dict(carried)
	if at_home:
		gameplay.home_from_dict(here)
	else:
		away.from_dict(here.get("run", {}))
		ocean.from_dict(here.get("ocean", {}))
	gameplay.land_from_dict(here.get("land", {}))
	var v: Dictionary = carried.get("vitals", {})
	player.health = maxf(v.get("health", 100.0), 1.0)
	player.stamina = v.get("stamina", 100.0)
	player.breath = v.get("breath", player.breath)
	player.set_lantern(v.get("lantern", false))
	if Session.arriving or not here.has("at"):
		_to_spawn()
	else:
		var p: Dictionary = here.at
		player.teleport(Vector3(p.x, maxf(p.y, data.height_at(p.x, p.z)) + 0.05, p.z), p.yaw)
		rig.yaw = p.cam_yaw
		rig.pitch = p.cam_pitch
	for id: String in here.get("found", []):
		places.found[id] = true
	if here.has("explored"):
		var raw := Marshalls.base64_to_raw(here.explored).decompress(WorldMap.CELLS * WorldMap.CELLS, FileAccess.COMPRESSION_DEFLATE)
		if raw.size() == WorldMap.CELLS * WorldMap.CELLS:
			world_map.explored = raw
			world_map._dirty = true


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and ready_to_play:
		save_game(false)


func _exit_tree() -> void:
	JobQueue.hurry = false
	get_viewport().disable_3d = false
	if _thread.is_started():
		_thread.wait_to_finish()
