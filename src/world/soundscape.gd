class_name Soundscape
extends Node3D
## Sounds that come from somewhere: the nearest bend of the river, the shore, places that hum, hiss or howl, and now and
## then a call, a crack or a rockfall in the distance. The beds of Ambience lie under it.

## biome -> {sound: [weight, "day" | "night" | "", metres near, metres far, volume dB, height]}
const CALLS := {
	WorldData.Biome.GRASSLAND: {hawk = [2.0, "day", 60, 130, -4.0, 40], wings = [1.0, "day", 14, 30, -8.0, 1], owl = [1.0, "night", 50, 110, -4.0, 6]},
	WorldData.Biome.TEMPERATE: {owl = [2.5, "night", 25, 80, -4.0, 8], creak = [1.5, "", 10, 35, -6.0, 5], snap = [1.6, "", 15, 45, -6.0, 0], wings = [1.6, "day", 12, 30, -7.0, 4], raven = [1.0, "day", 30, 80, -4.0, 14]},
	WorldData.Biome.ANCIENT: {creak = [3.0, "", 10, 45, -3.0, 9], owl = [2.5, "night", 25, 80, -4.0, 12], snap = [1.2, "", 15, 45, -5.0, 0], groan = [0.35, "night", 120, 200, 2.0, 0], raven = [0.8, "day", 30, 80, -5.0, 16]},
	WorldData.Biome.DARK: {creak = [2.5, "", 8, 35, -3.0, 6], snap = [2.4, "", 9, 40, -3.0, 0], screech = [1.0, "night", 40, 120, -3.0, 10], groan = [0.7, "", 110, 200, 2.0, 0], raven = [1.8, "day", 20, 70, -4.0, 12], howl = [0.8, "night", 120, 200, 0.0, 2]},
	WorldData.Biome.SWAMP: {drip = [1.5, "", 6, 20, -8.0, 3], screech = [0.8, "night", 50, 130, -4.0, 5], groan = [0.6, "", 90, 180, 1.0, 0], wings = [1.4, "", 14, 40, -7.0, 2], creak = [1.0, "", 10, 40, -5.0, 5]},
	WorldData.Biome.MOUNTAIN: {rockfall = [2.0, "", 60, 170, 2.0, 20], hawk = [1.6, "day", 60, 140, -3.0, 45], howl = [0.7, "night", 120, 220, 0.0, 10], raven = [1.0, "day", 40, 100, -4.0, 18]},
	WorldData.Biome.FROZEN: {ice_crack = [2.2, "", 50, 170, 0.0, 0], rockfall = [0.8, "", 80, 180, 0.0, 25], howl = [1.0, "night", 120, 220, 0.0, 6], groan = [0.4, "", 130, 220, 2.0, 0]},
	WorldData.Biome.WASTELAND: {rockfall = [1.6, "", 60, 160, 0.0, 14], raven = [1.4, "day", 30, 90, -4.0, 15], groan = [0.8, "", 110, 220, 3.0, 0], hawk = [0.8, "day", 70, 150, -4.0, 40]},
	WorldData.Biome.COAST: {gull = [3.0, "day", 25, 90, -4.0, 15], rockfall = [0.5, "", 60, 150, -2.0, 10], groan = [0.25, "night", 150, 250, 2.0, 0]},
}
const JUNGLE := {whoop = [2.6, "day", 30, 110, -3.0, 16], screech = [1.8, "", 35, 120, -4.0, 18], snap = [1.4, "", 10, 40, -4.0, 0], drip = [1.6, "", 5, 16, -8.0, 4], wings = [1.6, "", 12, 35, -6.0, 9], creak = [1.0, "", 12, 45, -5.0, 10], groan = [0.35, "night", 120, 200, 2.0, 0]}
const CAVE := {drip = [5.0, "", 3, 14, -6.0, 2], rockfall = [0.5, "", 25, 60, -8.0, 0], groan = [0.25, "", 60, 90, -4.0, 0]}
const FILES := {raven = "beasts/raven_call", howl = "beasts/wolf_howl", gull = "beasts/gull_call"}
## place -> [loop, volume dB, reach in metres, height]
const PLACES := {steam_vents = ["steam", -5.0, 55.0, 1.0], moonwell = ["hum", -8.0, 45.0, 1.0], crater = ["hum", -9.0, 60.0, 1.0], bloom = ["hum", -13.0, 40.0, 1.0], cavern = ["hollow_wind", -5.0, 60.0, 2.0], cave = ["hollow_wind", -7.0, 45.0, 2.0], mine = ["hollow_wind", -7.0, 45.0, 2.0], barrow = ["hollow_wind", -10.0, 30.0, 1.0], ziggurat = ["hum", -14.0, 50.0, 6.0], star_stones = ["hum", -13.0, 40.0, 2.0]}

var world: World
var _river: AudioStreamPlayer3D
var _shores: Array[AudioStreamPlayer3D] = []
var _spots := {}
var _voices: Array[AudioStreamPlayer3D] = []
var _next := 4.0
var _timer := 0.0
var _voice := 0
var _in_cave := false


func setup(w: World) -> void:
	world = w
	_river = _player(_loop("spot/stream"), 9.0, 95.0)
	for i in 2:
		_shores.append(_player(_loop("bed_shore"), 14.0, 190.0))
	for i in 5:
		_voices.append(_player(null, 22.0, 320.0))
	for bus: String in ["Effects", "Ambience"]:   # Echo, switched on underground.
		var b := AudioServer.get_bus_index(bus)
		if b >= 0 and _echo(b) < 0:
			var r := AudioEffectReverb.new()
			r.room_size = 0.82
			r.damping = 0.45
			r.wet = 0.24
			AudioServer.add_bus_effect(b, r)
			AudioServer.set_bus_effect_enabled(b, AudioServer.get_bus_effect_count(b) - 1, false)


func _exit_tree() -> void:
	_set_echo(false)


func _echo(bus: int) -> int:
	for i in AudioServer.get_bus_effect_count(bus):
		if AudioServer.get_bus_effect(bus, i) is AudioEffectReverb:
			return i
	return -1


func _set_echo(on: bool) -> void:
	_in_cave = on
	for bus: String in ["Effects", "Ambience"]:
		var b := AudioServer.get_bus_index(bus)
		if b >= 0 and _echo(b) >= 0:
			AudioServer.set_bus_effect_enabled(b, _echo(b), on)


func _loop(file: String) -> AudioStreamWAV:
	var s: AudioStreamWAV = load("res://assets/audio/%s.wav" % file)
	s.loop_mode = AudioStreamWAV.LOOP_FORWARD
	s.loop_begin = 0
	s.loop_end = int(s.get_length() * s.mix_rate)
	return s


func _player(s: AudioStream, unit: float, far: float) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.bus = "Ambience"
	p.stream = s
	p.unit_size = unit
	p.max_distance = far
	p.attenuation_filter_cutoff_hz = 7000.0
	p.volume_db = -60.0
	add_child(p)
	return p


func update(delta: float, at: Vector3, biome: int, cave: bool) -> void:
	if cave != _in_cave:
		_set_echo(cave)
	_timer -= delta
	if _timer <= 0.0:
		_timer = 0.4
		_place_water(at, cave)
		_place_spots(at)
	_fade(_river, delta)
	for s in _shores:
		_fade(s, delta)
	_next -= delta
	if _next <= 0.0:
		_next = randf_range(6.0, 22.0)
		call_out(at, biome, cave)


func _fade(p: AudioStreamPlayer3D, delta: float) -> void:
	var to: float = p.get_meta("db", -60.0)
	p.volume_db = move_toward(p.volume_db, to, delta * 26.0)
	if p.volume_db > -55.0 and not p.playing:
		p.play(randf() * 8.0)
	elif p.volume_db <= -59.0 and p.playing:
		p.stop()


## The river sounds from its nearest bend, the sea from the two nearest stretches of shore.
func _place_water(at: Vector3, cave: bool) -> void:
	var d := world.data
	var r := d.river_at(at.x, at.z).x
	if r < 90.0:
		var down := Vector2(d.river_at(at.x - 2.0, at.z).x - d.river_at(at.x + 2.0, at.z).x, d.river_at(at.x, at.z - 2.0).x - d.river_at(at.x, at.z + 2.0).x)
		var p := Vector2(at.x, at.z) + down.normalized() * r
		_river.global_position = Vector3(p.x, d.height_at(p.x, p.y) + 0.8, p.y)
	_river.set_meta("db", (-18.0 if cave else -3.0) if r < 90.0 else -60.0)
	var found: Array[Vector3] = []
	for step: float in [18.0, 45.0, 85.0, 140.0]:
		for i in 10:
			var v := Vector2(at.x, at.z) + Vector2.from_angle(i * TAU / 10.0) * step
			var h := d.height_at(v.x, v.y)
			if found.size() < 2 and h < 0.2 and h > -2.5 and (found.is_empty() or found[0].distance_to(Vector3(v.x, 0.0, v.y)) > 30.0):
				found.append(Vector3(v.x, 0.0, v.y))
	for i in 2:
		_shores[i].set_meta("db", (-20.0 if cave else -4.0) if i < found.size() else -60.0)
		if i < found.size():
			_shores[i].global_position = found[i] if not _shores[i].playing else _shores[i].global_position.lerp(found[i], 0.4)


func _place_spots(at: Vector3) -> void:
	for p: Dictionary in world.data.pois:
		var e: Array = PLACES.get(p.type, [])
		if e.is_empty():
			continue
		var near: bool = Vector2(p.x - at.x, p.z - at.z).length() < e[2] + 10.0
		if near and not _spots.has(p.id):
			var s := _player(_loop("spot/" + e[0]), 7.0, e[2])
			s.global_position = Vector3(p.x, world.data.height_at(p.x, p.z) + e[3], p.z)
			s.volume_db = e[1]
			s.play(randf() * 8.0)
			_spots[p.id] = s
		elif not near and _spots.has(p.id):
			_spots[p.id].queue_free()
			_spots.erase(p.id)


## One sound from somewhere around the player. Returns its name, "" when it stays quiet.
func call_out(at: Vector3, biome: int, cave: bool) -> String:
	var table: Dictionary = CAVE if cave else (JUNGLE if biome == WorldData.Biome.ANCIENT and Session.place.get("kind", "") == "jungle" else CALLS.get(biome, {}))
	var night := world.env.is_night()
	var fits := {}
	for id: String in table:
		if table[id][1] == "" or (table[id][1] == "night") == night:
			fits[id] = table[id][0]
	if fits.is_empty() or world.env.omen == &"still":
		return ""
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var id := String(Loot._pick(fits, rng))
	var e: Array = table[id]
	var v := Vector2.from_angle(randf() * TAU) * randf_range(e[2], e[3])
	var p := _voices[_voice]
	_voice = (_voice + 1) % _voices.size()
	p.stream = load("res://assets/audio/%s.wav" % FILES.get(id, "spot/" + id))
	p.global_position = Vector3(at.x + v.x, (at.y if cave else maxf(world.data.height_at(at.x + v.x, at.z + v.y), 0.0)) + e[5], at.z + v.y)
	p.volume_db = e[4] + randf_range(-3.0, 1.0)
	p.pitch_scale = randf_range(0.88, 1.12)
	p.play()
	return id
