class_name Ambience
extends Node
## Mixes looping ambience beds by biome, weather, time and nearby water, plays footsteps, thunder and music.

const BEDS: Array[String] = ["wind", "rain", "shore", "river", "birds", "night", "dark", "swamp", "cave"]
var room: StringName = &""      ## "home", "ruin" or "cave" while the player is indoors.
var _beds := {}
var _steps := {}
var _music := AudioStreamPlayer.new()
var _one_shots: Array[AudioStreamPlayer] = []
var _next := 0


func _ready() -> void:
	for b in BEDS:
		var p := AudioStreamPlayer.new()
		p.stream = _loop("bed_" + b)
		p.bus = "Ambience"
		p.volume_db = -80.0
		add_child(p)
		p.play(randf() * 4.0)
		_beds[b] = p
	for s: String in ["grass", "stone", "snow", "mud", "water"]:
		_steps[s] = load("res://assets/audio/step_%s.wav" % s)
	for i in 6:
		var p := AudioStreamPlayer.new()
		p.bus = "Ambience"
		add_child(p)
		_one_shots.append(p)
	_music.stream = _loop("music_hollow")
	_music.bus = "Music"
	_music.volume_db = -14.0
	add_child(_music)
	_music.play()


func _loop(file: String) -> AudioStreamWAV:
	var s: AudioStreamWAV = load("res://assets/audio/%s.wav" % file)
	s.loop_mode = AudioStreamWAV.LOOP_FORWARD
	s.loop_begin = 0
	s.loop_end = int(s.get_length() * s.mix_rate)
	return s


func update(delta: float, env: EnvironmentController, ambience: StringName, sea: float, river: float, altitude: float, underwater: bool) -> void:
	var st := env.state
	var night := 1.0 if env.is_night() else 0.0
	var calm: float = 1.0 - clampf(st.rain * 1.4 + st.storm, 0.0, 1.0)
	var woods := ambience in [&"meadow", &"forest"]
	var mix := {
		wind = 0.10 + st.wind * 0.55 + clampf(altitude / 400.0, 0.0, 0.35), rain = st.rain if env.temperature > 0.5 else 0.0,
		shore = sea, river = river * 0.8, birds = (0.5 if woods else 0.0) * (1.0 - night) * calm,
		night = (0.45 if woods or ambience == &"swamp" else 0.0) * night * calm, dark = 0.6 if ambience == &"dark" else 0.0, swamp = 0.5 if ambience == &"swamp" else 0.0, cave = 0.0,
	}
	if room != &"":
		var through: float = {home = 0.34, ruin = 0.7, cave = 0.12}.get(String(room), 1.0)
		for b: String in mix:
			mix[b] *= through
		mix.cave = 0.7 if room == &"cave" else 0.0
	for b: String in _beds:
		var v: float = mix[b] * (0.12 if underwater else 1.0)
		var p: AudioStreamPlayer = _beds[b]
		p.volume_db = lerpf(p.volume_db, linear_to_db(maxf(v, 0.0005)), 1.0 - exp(-delta * 1.4))
	_music.volume_db = lerpf(_music.volume_db, -13.0 if night > 0.5 or ambience == &"dark" else -18.0, delta * 0.2)


func step(surface: StringName, loudness: float) -> void:
	_shot(_steps[String(surface)], linear_to_db(loudness * 0.55), randf_range(0.88, 1.14))


func thunder(delay: float) -> void:
	await get_tree().create_timer(delay, false).timeout
	_shot(load("res://assets/audio/thunder.wav"), linear_to_db(clampf(1.2 - delay * 0.28, 0.2, 1.0)), randf_range(0.8, 1.1))


func chime() -> void:
	_shot(load("res://assets/audio/discover.wav"), -7.0, 1.0)


func _shot(s: AudioStream, db: float, pitch: float) -> void:
	var p := _one_shots[_next]
	_next = (_next + 1) % _one_shots.size()
	p.stream = s
	p.volume_db = db
	p.pitch_scale = pitch
	p.play()
