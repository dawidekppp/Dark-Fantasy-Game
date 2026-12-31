class_name Ambience
extends Node
## Mixes looping ambience beds by biome, weather, time and nearby water, plays footsteps, thunder and music.

const BEDS: Array[String] = ["deep", "abyss", "wind", "rain", "shore", "river", "birds", "night", "dark", "swamp", "cave", "town", "leaves", "jungle", "heights", "sea", "wastes", "hoar", "downs", "drips"]
const TUNES := {hollow = -13.0, day = -17.0, village = -17.0, battle = -11.0}
var threat := false             ## Something is hunting the player.
var town := 0.0                 ## 1 in the middle of a busy village.
var open_sea := 0.0            ## 1 far out on the water.
var hush := false              ## No bird, no cricket.
var room: StringName = &""      ## "home", "ruin" or "cave" while the player is indoors.
var depth := 0.0                ## Metres of water above the listener.
var _beds := {}
var _steps := {}
var _music := {}
var _tune := "hollow"
var _calm := 0.0                ## Seconds since the last threat.
var _rest := 0.0                ## Counts the pause between two pieces.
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
	for t: String in TUNES:
		var p := AudioStreamPlayer.new()
		p.stream = _loop("music_" + t)
		p.bus = "Music"
		p.volume_db = -60.0
		add_child(p)
		_music[t] = p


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
	var woods := ambience in [&"meadow", &"forest", &"downs", &"hoar"]
	var trees := ambience in [&"forest", &"hoar", &"dark", &"jungle"]
	if hush:
		night = 0.0
		calm = 0.0
	var mix := {
		wind = 0.10 + st.wind * 0.55 + clampf(altitude / 400.0, 0.0, 0.35), rain = st.rain if env.temperature > 0.5 else 0.0,
		shore = sea * 0.4, river = river * 0.3, birds = (0.5 if woods else 0.0) * (1.0 - night) * calm,
		night = (0.45 if woods or ambience == &"swamp" else 0.0) * night * calm, dark = 0.6 if ambience == &"dark" else 0.0, swamp = 0.5 if ambience == &"swamp" else 0.0, cave = 0.0, town = town * 0.42 * calm,
		leaves = (0.16 + st.wind * 0.55) if trees else 0.0, jungle = (0.72 - 0.25 * night) * calm if ambience == &"jungle" else 0.0,
		heights = (0.24 + st.wind * 0.42) if ambience == &"heights" else 0.0, sea = open_sea * 0.75, wastes = 0.3 + st.wind * 0.25 if ambience == &"wastes" else 0.0,
		hoar = 0.5 * calm if ambience == &"hoar" else 0.0, downs = (0.24 + st.wind * 0.4) * (1.0 - 0.6 * night) if ambience == &"downs" else 0.0, drips = 0.0,
	}
	mix.deep = 0.0
	mix.abyss = 0.0
	if room != &"":
		var through: float = {home = 0.34, ruin = 0.7, cave = 0.12}.get(String(room), 1.0)
		for b: String in mix:
			mix[b] *= through
		mix.cave = 0.7 if room == &"cave" else 0.0
		mix.drips = 0.42 if room == &"cave" else 0.0
	if underwater:
		for b: String in mix:
			mix[b] *= 0.06
		mix.deep = lerpf(0.62, 0.3, smoothstep(10.0, 40.0, depth))
		mix.abyss = smoothstep(14.0, 45.0, depth) * 0.75
	for b: String in _beds:
		var v: float = mix[b]
		var p: AudioStreamPlayer = _beds[b]
		p.volume_db = lerpf(p.volume_db, linear_to_db(maxf(v, 0.0005)), 1.0 - exp(-delta * 1.4))
	_play_music(delta, night > 0.5 or ambience in [&"dark", &"swamp", &"wastes"] or room in [&"cave", &"ruin"])


## One tune at a time, faded into each other. Quiet tunes leave a pause after a while, so silence keeps its place.
func _play_music(delta: float, gloomy: bool) -> void:
	_calm = 0.0 if threat else _calm + delta
	_tune = "battle" if _calm < 6.0 and (threat or _tune == "battle") else ("hollow" if gloomy else ("village" if town > 0.1 else "day"))
	_rest += delta
	var pause := _tune != "battle" and fmod(_rest, 300.0) > 210.0
	for t: String in TUNES:
		var p: AudioStreamPlayer = _music[t]
		var on := t == _tune and not pause
		if on and not p.playing:
			p.volume_db = -45.0
			p.play()
		p.volume_db = move_toward(p.volume_db, TUNES[t] if on else -60.0, delta * (30.0 if t == "battle" and on else 7.0))
		if p.playing and p.volume_db <= -59.0:
			p.stop()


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
