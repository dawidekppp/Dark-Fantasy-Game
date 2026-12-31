class_name CombatView
extends CanvasLayer
## What a fight looks and sounds like for the player: red edges and shake when hit, a bar for the creature
## that was struck last, sword sounds and the thud of very heavy animals.

const SOUNDS := "res://assets/audio/beasts/"

var world: World
var _red := ColorRect.new()
var _pain := 0.0
var _box := VBoxContainer.new()
var _name := UiKit.shadowed(UiKit.label("", 20, UiKit.BONE))
var _bar := ProgressBar.new()
var _target: Creature
var _target_time := 0.0
var _players: Array[AudioStreamPlayer3D] = []
var _next := 0


func _init() -> void:
	layer = 4


func _ready() -> void:
	var m := ShaderMaterial.new()
	m.shader = Shader.new()
	m.shader.code = "shader_type canvas_item; uniform float amount = 0.0; void fragment() { vec2 d = UV - 0.5; float e = smoothstep(0.25, 0.75, length(d)); COLOR = vec4(0.32, 0.01, 0.0, e * amount); }"
	_red.material = m
	_red.set_anchors_preset(Control.PRESET_FULL_RECT)
	_red.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_red.visible = false
	add_child(_red)
	_box.theme = UiKit.theme()
	_box.anchor_left = 0.5
	_box.anchor_right = 0.5
	_box.offset_left = -170
	_box.offset_right = 170
	_box.offset_top = 96
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.modulate.a = 0.0
	_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_box.add_child(_name)
	_bar.show_percentage = false
	_bar.custom_minimum_size = Vector2(340, 9)
	_bar.add_theme_stylebox_override("background", UiKit.box(Color(0.02, 0.02, 0.02, 0.62), Color(0.5, 0.43, 0.3, 0.5), 1, 0))
	_bar.add_theme_stylebox_override("fill", UiKit.box(UiKit.BLOOD, Color.TRANSPARENT, 0, 0))
	_box.add_child(_bar)
	add_child(_box)
	for i in 8:
		var a := AudioStreamPlayer3D.new()
		a.unit_size = 9.0
		a.max_distance = 260.0
		_players.append(a)
		add_child(a)


func setup(w: World) -> void:
	world = w
	w.player.struck.connect(_on_struck)
	w.player.combat.swung.connect(func(hit: bool) -> void:
		if hit:
			sound("hit", w.player.global_position, -2.0)
			w.rig.shake(0.35))
	w.creatures.creature_hit.connect(func(c: Creature) -> void:
		_target = c
		_target_time = 5.0)
	w.creatures.heavy_step.connect(_on_heavy_step)


func sound(file: String, at: Vector3, db := 0.0, pitch := 1.0, carries := 9.0) -> void:
	var p := _players[_next]
	_next = (_next + 1) % _players.size()
	p.stream = load(SOUNDS + file + ".wav")
	p.global_position = at + Vector3.UP
	p.volume_db = db
	p.unit_size = carries
	p.max_distance = 260.0 if carries < 10.0 else 800.0
	p.pitch_scale = pitch * randf_range(0.93, 1.07)
	p.play()


func _on_struck(amount: float, _from: Vector3) -> void:
	_pain = clampf(_pain + amount / 45.0, 0.35, 1.0)
	world.rig.shake(clampf(amount / 30.0, 0.4, 1.1))
	sound("player_hurt", world.player.global_position, -4.0)
	sound("hit", world.player.global_position, 0.0, 0.8)


func _on_heavy_step(at: Vector3, strength: float) -> void:
	var d := at.distance_to(world.player.global_position)
	var reach := 55.0 * maxf(strength, 1.0)
	if d < reach:
		world.rig.shake(minf(strength, 1.6) * pow(1.0 - d / reach, 2.0) * 0.75)
	if strength > 0.6:   # Giants are heard long before they are seen.
		if d < 260.0 + 230.0 * strength:
			sound("giant_step", at, 2.0 + 4.0 * strength, 1.18 - strength * 0.16, 46.0)
	elif d < 150.0:
		sound("heavy_step", at, 4.0 * strength, 1.1 - strength * 0.15)


func _process(delta: float) -> void:
	if world == null:
		return
	if world.player.animator and world.player.combat._hit_in > 0.0 and not has_meta("whoosh"):
		set_meta("whoosh", true)
		sound("swing", world.player.global_position, -6.0)
	elif world.player.combat._hit_in <= 0.0 and has_meta("whoosh"):
		remove_meta("whoosh")
	_pain = maxf(_pain - delta * 0.9, 0.0)
	var low := smoothstep(38.0, 8.0, world.player.health) * 0.55
	var a := maxf(_pain, low)
	_red.visible = a > 0.01
	(_red.material as ShaderMaterial).set_shader_parameter("amount", a)
	_target_time -= delta
	if _target and is_instance_valid(_target) and _target_time > 0.0 and (not _target.dead or _target_time > 3.6):
		_name.text = _target.def.title
		_bar.max_value = _target.def.health * _target.size
		_bar.value = _target.health
		_box.modulate.a = move_toward(_box.modulate.a, 1.0, delta * 6.0)
	else:
		_box.modulate.a = move_toward(_box.modulate.a, 0.0, delta * 2.0)
