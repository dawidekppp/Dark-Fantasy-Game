class_name Happenings
extends Node3D
## What goes on in the land while the player is there: herds on the move, lights that lead somewhere, a falling star, tremors
## and strange skies. Something happens every few minutes; the great things are rare. Child of ExpeditionRun.

const FIRST := Vector2(110.0, 220.0)       ## Seconds until the first event, and between two of them.
const PAUSE := Vector2(210.0, 400.0)
const GUIDE_SPEED := 4.2
const GUIDE_REACH := 700.0                  ## The lights and the hart never lead further than this.
## event -> [weight, "day", "night" or "", regions it belongs to (none = everywhere), once a trip]
const EVENTS := {
	migration = [3.0, "", ["temperate", "ancient", "mountain", "frozen", "plains", "peaks", "wasteland", "jungle"], false],
	wisps = [2.4, "night", ["swamp", "dark", "ancient", "jungle", "temperate"], true],
	hart = [1.1, "day", ["temperate", "ancient", "plains", "dark", "mountain"], true],
	star = [0.55, "night", [], true],
	tremor = [1.4, "", ["mountain", "wasteland", "peaks", "coast"], true],
	aurora = [1.6, "night", ["frozen", "peaks", "mountain", "plains"], true],
	red_moon = [0.7, "night", [], true],
	ember_rain = [1.3, "", ["wasteland"], true],
	stillness = [1.0, "", [], true],
}
const HERDS := {temperate = &"deer", ancient = &"deer", plains = &"deer", mountain = &"goat", frozen = &"goat", peaks = &"goat", wasteland = &"goat", jungle = &"boar"}
const SKY_SECONDS := 260.0

var run: ExpeditionRun
var game: Gameplay
var world: World
var extra: Array[Dictionary] = []          ## Places that came into being during the stay.
var done := {}                             ## Event -> how often it happened here.
var _next := 0.0
var _rng := RandomNumberGenerator.new()
var _herd: Herd
var _way := Vector3.ZERO
var _march := 0.0
var _lights: Array[Node3D] = []
var _guide := Vector3.INF                  ## Where the lights hover now.
var _goal := {}
var _guide_left := 0.0
var _hart: Herd
var _hart_goal := {}
var _sky_left := 0.0
var _bold := 1.0


func setup(r: ExpeditionRun) -> void:
	run = r
	game = r.game
	world = r.world
	_rng.randomize()
	_next = _rng.randf_range(FIRST.x, FIRST.y)


func _process(delta: float) -> void:
	if world == null or not world.ready_to_play or run._leaving:
		return
	_move_herd(delta)
	_lead(delta)
	_lead_hart(delta)
	if _sky_left > 0.0:
		_sky_left -= delta
		if _sky_left <= 0.0:
			_clear_sky()
	_next -= delta
	if _next <= 0.0:
		_next = _rng.randf_range(PAUSE.x, PAUSE.y)
		for attempt in 4:   # Not every event finds room everywhere: then something else happens.
			if happen(_choose()):
				break


func _choose() -> String:
	var night := game.is_night()
	var fits := {}
	for id: String in EVENTS:
		var e: Array = EVENTS[id]
		if (e[1] == "night" and not night) or (e[1] == "day" and night) or (not e[2].is_empty() and not run.place.kind in e[2]) or (e[3] and done.has(id)):
			continue
		fits[id] = e[0] / (1.0 + float(done.get(id, 0)))
	return String(Loot._pick(fits, _rng)) if not fits.is_empty() else ""


## Starts an event. Also used by tests. False when the land has no room for it.
func happen(id: String) -> bool:
	var ok := false
	match id:
		"migration": ok = _start_herd()
		"wisps": ok = _start_wisps()
		"hart": ok = _start_hart()
		"star": ok = _fall()
		"tremor": ok = _quake()
		"aurora": ok = _sky("aurora", "Green fire over the hills", "As long as it burns, the beasts lie still", 0.35)
		"red_moon": ok = _sky("red", "The moon comes up red", "Everything with teeth is awake", 1.8)
		"ember_rain": ok = _sky("embers", "It is snowing embers", "Far away a mountain is burning", 1.0)
		"stillness": ok = _sky("still", "No bird, no wind", "The land holds its breath", 0.15)
	if ok:
		done[id] = int(done.get(id, 0)) + 1
		game.count("happenings")
	return ok


func _here() -> Vector3:
	return world.player.global_position


# ---------------------------------------------------------------- herds on the move

func _start_herd() -> bool:
	if _herd:
		return false
	var data := world.data
	var p := _here()
	for attempt in 24:
		var from := Vector2.from_angle(_rng.randf() * TAU)
		var side := from.orthogonal() * _rng.randf_range(-45.0, 45.0)
		var x := p.x + from.x * 125.0 + side.x
		var z := p.z + from.y * 125.0 + side.y
		var h := data.height_at(x, z)
		if h < 1.5 or data.rim_at(x, z) > -60.0 or data.water_level_at(x, z, h) > h or data.normal_at(x, z, 6.0).y < 0.86:
			continue
		var def := Species.of(HERDS.get(run.place.kind, &"deer"))
		_herd = world.creatures.spawn_group(def, Vector3(x, h, z), _rng.randi_range(9, 14), "migration", _rng)
		_way = Vector3(-from.x, 0, -from.y).rotated(Vector3.UP, _rng.randf_range(-0.35, 0.35))
		_march = 110.0
		world.hud.toast("Hooves, a great many of them. A herd is on the move to the %s." % PlaceInfo.bearing(Vector2.ZERO, Vector2(_way.x, _way.z)))
		return true
	return false


func _move_herd(delta: float) -> void:
	if _herd == null:
		return
	_march -= delta
	var to := _herd.home + _way * delta * 2.6
	var h := world.data.height_at(to.x, to.z)
	if world.data.rim_at(to.x, to.z) > -40.0 or world.data.water_level_at(to.x, to.z, h) > h + 0.6:   # Turn along the obstacle.
		_way = _way.rotated(Vector3.UP, 0.6)
	else:
		_herd.home = Vector3(to.x, h, to.z)
	if _march <= 0.0 or _herd.alive() == 0:
		_herd = null


# ---------------------------------------------------------------- guides

## A hidden place within reach. The lands are wide and hold few of them, so where none is near, there is one now.
func _secret_near(wonder: bool) -> Dictionary:
	var at := Vector2(_here().x, _here().z)
	for sort: bool in ([true] if wonder else [false, true]):
		var p := run.finds.nearest_secret(at, sort)
		if not p.is_empty() and (p.type != "cache") == sort and Vector2(p.x, p.z).distance_to(at) < GUIDE_REACH:
			return p
	var v := _spot(200.0, GUIDE_REACH - 60.0)
	return {} if v == Vector2.INF else _add_place("bloom" if wonder else "cache", v)


func _start_wisps() -> bool:
	if not _lights.is_empty():
		return false
	_goal = _secret_near(false)
	if _goal.is_empty():
		return false
	var way := Vector3(_goal.x - _here().x, 0, _goal.z - _here().z).normalized()
	_guide = _here() + way * 16.0
	_guide_left = 480.0
	for i in 3:
		var n := MeshInstance3D.new()
		var ball := SphereMesh.new()
		ball.radius = 0.07
		ball.height = 0.14
		ball.radial_segments = 10
		ball.rings = 5
		n.mesh = ball
		n.material_override = MaterialLibrary.get_material("glow_pale")
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var l := OmniLight3D.new()
		l.light_color = Color(0.55, 0.8, 1.0)
		l.omni_range = 7.0
		l.light_energy = 1.4
		n.add_child(l)
		add_child(n)
		n.global_position = _guide + Vector3(0, 1.5, 0)
		_lights.append(n)
	world.hud.toast("Small lights between the trees. They wait when you stop.")
	return true


## The lights keep a little ahead and wait for whoever falls behind.
func _lead(delta: float) -> void:
	if _lights.is_empty():
		return
	_guide_left -= delta
	var at := _here()
	var to := Vector3(_goal.x - _guide.x, 0, _goal.z - _guide.z)
	if (at - _guide).length() < 20.0 and to.length() > 1.5:
		_guide += to.normalized() * delta * GUIDE_SPEED
	_guide.y = maxf(world.data.height_at(_guide.x, _guide.z), 0.0)
	var t := Time.get_ticks_msec() * 0.001
	for i in _lights.size():
		var spin := t * (0.7 + 0.2 * i) + i * 2.1
		_lights[i].global_position = _lights[i].global_position.lerp(_guide + Vector3(cos(spin) * 0.9, 1.3 + sin(t * 1.7 + i) * 0.4, sin(spin) * 0.9), 1.0 - exp(-delta * 3.0))
	if to.length() <= 2.0 and Vector2(at.x - _guide.x, at.z - _guide.z).length() < 12.0:
		game.chart.hear(_goal.id)
		world.ambience.chime()
		world.hud.toast("The lights go out. Look around you.")
		_guide_left = 0.0
	if _guide_left <= 0.0 or not game.is_night():
		for l in _lights:
			l.queue_free()
		_lights.clear()


func _start_hart() -> bool:
	if _hart:
		return false
	_hart_goal = _secret_near(true)
	if _hart_goal.is_empty():
		return false
	var way := Vector3(_hart_goal.x - _here().x, 0, _hart_goal.z - _here().z).normalized()
	var at := _here() + way * 38.0
	for turn: float in [0.0, 0.5, -0.5, 1.0, -1.0, 1.6, -1.6]:   # Beside the water, not in it.
		at = _here() + way.rotated(Vector3.UP, turn) * 38.0
		at.y = world.data.height_at(at.x, at.z)
		if world.data.water_level_at(at.x, at.z, at.y) <= at.y:
			break
	_hart = world.creatures.spawn_group(Species.of(&"deer"), at, 1, "hart", _rng)
	for c in _hart.members:
		c.scale *= 1.2
		var white := StandardMaterial3D.new()
		white.albedo_color = Color(0.92, 0.94, 1.0, 0.75)
		white.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		white.emission_enabled = true
		white.emission = Color(0.55, 0.62, 0.75)
		white.emission_energy_multiplier = 0.35
		for m: MeshInstance3D in c.find_children("*", "MeshInstance3D", true, false):
			m.material_overlay = white
	world.hud.announce("The White Hart", "Few have seen it. It never runs far, and never without a reason")
	return true


func _lead_hart(delta: float) -> void:
	if _hart == null:
		return
	if _hart.alive() == 0:
		_hart = null
		return
	if (_hart.centre() - _here()).length() > 45.0:   # Always a stretch ahead, towards what lies hidden.
		return
	var to := Vector3(_hart_goal.x - _hart.home.x, 0, _hart_goal.z - _hart.home.z)
	if to.length() > 5.0:
		_hart.home += to.normalized() * delta * 5.0
		_hart.home.y = world.data.height_at(_hart.home.x, _hart.home.z)
	elif Vector2(_hart_goal.x - _here().x, _hart_goal.z - _here().z).length() < 30.0:   # From here on it is a deer like any other.
		_hart = null
		game.chart.hear(_hart_goal.id)
		world.ambience.chime()
		world.hud.toast("The hart stands still and looks at you. This is the place.")


# ---------------------------------------------------------------- new ground

## A free spot some way off that can be reached on foot: beside a known place, or straight across open ground.
func _spot(near: float, far: float) -> Vector2:
	var data := world.data
	var p := Vector2(_here().x, _here().z)
	var from := data.pois.filter(func(q: Dictionary) -> bool: return not q.type in WildPlaces.SECRET and Vector2(q.x, q.z).distance_to(p) > near and Vector2(q.x, q.z).distance_to(p) < far)
	if not from.is_empty():
		for attempt in 200:
			var q: Dictionary = from[_rng.randi() % from.size()]
			var v := Vector2(q.x, q.z) + Vector2.from_angle(_rng.randf() * TAU) * (WildPlaces.clearing(q.type) + _rng.randf_range(28.0, 60.0))
			if absf(data.height_at(v.x, v.y) - data.height_at(q.x, q.z)) < 14.0 and _is_free(v):
				return v
	for attempt in 300:
		var v := p + Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(near, far)
		if _is_free(v) and _can_walk(p, v):
			return v
	return Vector2.INF


func _is_free(v: Vector2) -> bool:
	var data := world.data
	var h := data.height_at(v.x, v.y)
	var low := 0.4 if run.place.kind == "swamp" else 1.5   # A swamp has hardly any higher ground.
	if h < low or data.rim_at(v.x, v.y) > -55.0 or data.water_level_at(v.x, v.y, h) > h - low * 0.2 or data.normal_at(v.x, v.y, 7.0).y < 0.92:
		return false
	if world.creatures.giants and world.creatures.giants.crosses(v):
		return false
	return not data.pois.any(func(o: Dictionary) -> bool: return Vector2(o.x, o.z).distance_to(v) < 34.0)


## Whether the straight way is neither too steep nor under deep water.
func _can_walk(a: Vector2, b: Vector2) -> bool:
	var data := world.data
	var steps := ceili(a.distance_to(b) / 6.0)
	var last := data.height_at(a.x, a.y)
	for i in range(1, steps + 1):
		var v := a.lerp(b, float(i) / steps)
		var h := data.height_at(v.x, v.y)
		if absf(h - last) > 4.6 or data.water_level_at(v.x, v.y, h) > h + 0.9:
			return false
		last = h
	return true


func _add_place(type: String, v: Vector2, more := {}) -> Dictionary:
	var names: Array = WildPlaces.KINDS[type][1]
	var p := {id = "%s_new%d" % [type, extra.size()], type = type, name = names[_rng.randi() % names.size()], x = v.x, z = v.y, rot = _rng.randf() * TAU}
	p.merge(more)
	extra.append(p)
	world.data.pois.append(p)
	return p


func _fall() -> bool:
	var v := _spot(190.0, 750.0)
	if v == Vector2.INF:
		return false
	var p := _add_place("crater", v, {item = "star_iron", pieces = [1, 1], amount = 1 + int(run.place.tier)})
	var ground := Vector3(v.x, world.data.height_at(v.x, v.y), v.y)
	var streak := MeshInstance3D.new()
	var body := CapsuleMesh.new()
	body.radius = 2.2
	body.height = 90.0
	streak.mesh = body
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(3.0, 3.6, 5.0)
	m.disable_fog = true
	streak.material_override = m
	streak.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(streak)
	var start := ground + Vector3(_rng.randf_range(-600, 600), 900.0, _rng.randf_range(-600, 600))
	streak.global_transform = Transform3D(Basis(Quaternion(Vector3.UP, (ground - start).normalized())), start)
	var t := create_tween()
	t.tween_property(streak, "global_position", ground, 2.1).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	t.tween_callback(func() -> void:
		streak.queue_free()
		world.env.flash(1.4)
		var far := _here().distance_to(ground)
		world.ambience.thunder(clampf(far / 340.0, 0.1, 2.6))
		get_tree().create_timer(far / 340.0, false).timeout.connect(func() -> void: world.rig.shake(clampf(260.0 / far, 0.25, 1.1)))
		game.chart.hear(p.id)
		world.hud.announce("A star has fallen", "It came down to the %s, not %s away" % [PlaceInfo.bearing(Vector2(_here().x, _here().z), v), PlaceInfo.distance_text(ceilf(far / 100.0) * 100.0)]))
	return true


func _quake() -> bool:
	var v := _spot(60.0, 600.0)
	if v == Vector2.INF:
		return false
	var p := _add_place("cache", v) if _rng.randf() < 0.55 else _add_place("motherlode", v, Wonders.goods("motherlode", run.place, _rng))
	world.ambience.thunder(0.0)
	for i in 5:
		get_tree().create_timer(i * 0.45, false).timeout.connect(func() -> void: world.rig.shake(1.0 - i * 0.14))
	game.chart.hear(p.id)
	world.hud.toast("The ground shook. To the %s a slope has come down, and something lies open." % PlaceInfo.bearing(Vector2(_here().x, _here().z), v))
	return true


# ---------------------------------------------------------------- strange skies

func _sky(kind: String, title: String, sub: String, bold: float) -> bool:
	if _sky_left > 0.0:
		return false
	world.env.omen = StringName(kind)
	if kind in ["aurora", "red"]:
		world.env.set_weather(&"clear")
	_sky_left = SKY_SECONDS
	_bold = world.creatures.boldness
	world.creatures.boldness = _bold * bold
	world.hud.announce(title, sub)
	return true


func _clear_sky() -> void:
	world.env.omen = &""
	world.creatures.boldness = _bold


# ---------------------------------------------------------------- saving

func to_dict() -> Dictionary:
	return {extra = extra.duplicate(true), done = done.duplicate()}


func from_dict(d: Dictionary) -> void:
	for p: Dictionary in d.get("extra", []):
		extra.append(p)
		world.data.pois.append(p)
	done = d.get("done", {})
