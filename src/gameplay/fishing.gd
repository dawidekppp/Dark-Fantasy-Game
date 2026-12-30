class_name Fishing
extends Node3D
## A line in the water. Cast from the bank, wait for the float to dip, pull in time.

enum State { IDLE, WAIT, BITE }

var game: Gameplay
var state := State.IDLE
var _float := MeshInstance3D.new()
var _line := MeshInstance3D.new()
var _spot := Vector3.ZERO
var _timer := 0.0
var _t := 0.0
var _rng := RandomNumberGenerator.new()


func setup(g: Gameplay) -> void:
	game = g
	_rng.randomize()
	var m := SphereMesh.new()
	m.radius = 0.05
	m.height = 0.12
	_float.mesh = m
	_float.material_override = MaterialLibrary.get_material("cloth_red")
	_line.mesh = ImmediateMesh.new()
	_line.material_override = MaterialLibrary.get_material("c_c8c0a8_90")
	add_child(_float)
	add_child(_line)
	visible = false


## Prompt, and the action when `use` is true. Called by the interactor when nothing else is in reach.
func act(use: bool) -> String:
	match state:
		State.IDLE:
			var s := _water_ahead()
			if s == Vector3.INF:
				return ""
			if use:
				_cast(s)
			return "Cast a line"
		State.WAIT:
			if use:
				_stop("You pull the line in. Too early.")
			return "Wait for the float to dip"
		State.BITE:
			if use:
				_catch()
			return "Pull!"
	return ""


func _water_ahead() -> Vector3:
	var p := game.world.player
	if p.mode != Player.Mode.GROUND or p.velocity.length() > 0.6 or p.water_level > p.global_position.y + 0.5 or not game.hands_free():
		return Vector3.INF
	var dir := Basis(Vector3.UP, game.world.rig.yaw) * Vector3.FORWARD
	var d := game.world.data
	for r: float in [3.0, 4.5, 6.0]:
		var q := p.global_position + dir * r
		var h := d.height_at(q.x, q.z)
		var w := d.water_level_at(q.x, q.z, h)
		if w - h > 0.55 and absf(w - p.global_position.y) < 2.5:
			return Vector3(q.x, w, q.z)
	return Vector3.INF


func _cast(s: Vector3) -> void:
	_spot = s
	state = State.WAIT
	visible = true
	_timer = _rng.randf_range(3.5, 9.0)
	_t = 0.0
	game.sound(&"splash", s)


func _stop(text: String) -> void:
	state = State.IDLE
	visible = false
	if text != "":
		game.world.hud.toast(text)


func _catch() -> void:
	var b := game.world.data.biome_at(_spot.x, _spot.z)
	var lake := game.world.data.lake_at(_spot.x, _spot.z) >= 0
	var id: StringName = &"trout"
	if b in [WorldData.Biome.COAST, WorldData.Biome.OCEAN]:
		id = &"cod" if _rng.randf() < 0.8 else &"crab_meat"
	elif lake and _rng.randf() < 0.45:
		id = &"pike"
	var s := ItemStack.make(id, 1, clampf(_rng.randfn(0.55, 0.18), 0.1, 1.0))
	_stop("")
	game.sound(&"splash", _spot)
	game.collect(s)
	if s.count > 0:
		game.drop_stack(s, game.world.player.global_position)


func _process(delta: float) -> void:
	if state == State.IDLE:
		return
	_t += delta
	_timer -= delta
	var p := game.world.player
	if p.global_position.distance_to(_spot) > 9.0 or p.velocity.length() > 2.0 or p.mode != Player.Mode.GROUND:
		_stop("")
		return
	if _timer <= 0.0:
		if state == State.WAIT:
			state = State.BITE
			_timer = 1.1
			game.sound(&"splash", _spot)
		else:
			_stop("It got away.")
			return
	var dip := -0.09 - 0.05 * sin(_t * 22.0) if state == State.BITE else sin(_t * 2.0) * 0.012
	_float.global_position = _spot + Vector3(0, dip + 0.02, 0)
	var im: ImmediateMesh = _line.mesh
	im.clear_surfaces()
	im.surface_begin(Mesh.PRIMITIVE_LINE_STRIP)
	var a := p.global_position + Vector3(0, 1.3, 0) + Basis(Vector3.UP, p.facing()) * Vector3(-0.25, 0, 0.45)
	for i in 13:
		var f := i / 12.0
		im.surface_add_vertex(a.lerp(_float.global_position, f) - Vector3(0, sin(f * PI) * (0.5 if state == State.WAIT else 0.1), 0))
	im.surface_end()
	_line.global_transform = Transform3D.IDENTITY
