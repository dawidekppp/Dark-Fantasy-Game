class_name Swarms
extends Node3D
## The smallest animals: butterflies over flowers and herbs by day, fireflies after dark, midges over wet ground.
## They gather where something worth picking grows, so following them pays. They vanish in rain and near a giant hunter, and
## scatter when somebody runs through them. A whole swarm is one draw call and costs no thinking.

const COUNT := 5                    ## Swarms at once.
const REACH := 62.0
const KINDS := {
	butterfly = {n = 18, size = 0.055, spread = 2.6, pace = 0.9, beat = 15.0, glow = 0.0, tint = Color(0.86, 0.62, 0.26)},
	white = {n = 20, size = 0.045, spread = 2.4, pace = 1.0, beat = 17.0, glow = 0.0, tint = Color(0.82, 0.84, 0.78)},
	firefly = {n = 30, size = 0.02, spread = 4.2, pace = 0.45, beat = 40.0, glow = 1.0, tint = Color(0.72, 0.95, 0.32)},
	midge = {n = 46, size = 0.011, spread = 1.5, pace = 2.6, beat = 50.0, glow = 0.0, tint = Color(0.16, 0.14, 0.12)},
}

var world: World
var _swarms: Array[MultiMeshInstance3D] = []
var _timer := 0.0


func setup(w: World) -> void:
	world = w


func _process(delta: float) -> void:
	if world == null or not world.ready_to_play:
		return
	var p := world.player.global_position
	for s in _swarms:
		var near := Vector2(s.global_position.x - p.x, s.global_position.z - p.z).length() < 4.5 and world.creatures.player_noise > 0.95
		var fear: float = move_toward(s.get_meta("alarm"), 1.0 if near else 0.0, delta * (2.2 if near else 0.25))
		s.set_meta("alarm", fear)
		s.set_instance_shader_parameter("alarm", fear)
		var there: float = move_toward(s.get_meta("amount"), 1.0 if _fits(s.get_meta("kind"), s.global_position) else 0.0, delta * 0.4)
		s.set_meta("amount", there)
		s.set_instance_shader_parameter("amount", there)
	_timer -= delta
	if _timer > 0.0:
		return
	_timer = 1.3
	for s: MultiMeshInstance3D in _swarms.duplicate():
		if s.global_position.distance_to(p) > REACH * 1.35 or (s.get_meta("amount") <= 0.0 and s.get_meta("age", 0) > 3):
			_swarms.erase(s)
			s.queue_free()
		else:
			s.set_meta("age", s.get_meta("age", 0) + 1)
	if _swarms.size() < COUNT:
		_gather(p)


## Weather, hour and neighbours a kind puts up with.
func _fits(kind: String, at: Vector3) -> bool:
	var wet: float = EnvironmentController.WEATHER[world.env.weather].rain
	var night := world.env.is_night()
	return wet < 0.1 and not world.creatures.is_hushed(at.x, at.z) and (kind == "midge" or night == (kind == "firefly"))


func _gather(p: Vector3) -> void:
	var a := randf() * TAU
	var c := p + Vector3(cos(a), 0, sin(a)) * randf_range(14.0, REACH)
	var k := Vector2i(floori(c.x / Forage.CHUNK), floori(c.z / Forage.CHUNK))
	var finds := world.gameplay.forage.finds(k).filter(func(f: Array) -> bool: return Items.of(f[0]).category in [&"plant", &"ingredient"])
	if finds.is_empty():
		return
	var at: Vector3 = finds[randi() % finds.size()][2]
	if at.distance_to(p) > REACH or at.distance_to(p) < 9.0 or _swarms.any(func(s: Node3D) -> bool: return s.global_position.distance_to(at) < 12.0):
		return
	var biome := world.data.biome_at(at.x, at.z, at.y)
	if biome in [WorldData.Biome.FROZEN, WorldData.Biome.MOUNTAIN, WorldData.Biome.WASTELAND]:
		return
	var kind := "firefly" if world.env.is_night() else ("midge" if biome == WorldData.Biome.SWAMP else ("butterfly" if randf() < 0.55 else "white"))
	if not _fits(kind, at):
		return
	var s := _make(kind)
	add_child(s)
	s.global_position = at
	_swarms.append(s)


func _make(kind: String) -> MultiMeshInstance3D:
	var k: Dictionary = KINDS[kind]
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/insect.gdshader")
	for u: String in ["spread", "pace", "beat", "glow", "tint"]:
		mat.set_shader_parameter(u, k[u])
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var w: float = k.size
	for side: float in [-1.0, 1.0]:
		var pts: Array[Vector3] = [Vector3(0.0, 0, -w * 0.6), Vector3(side * w, 0, -w * 0.8), Vector3(side * w, 0, w * 0.7), Vector3(0.0, 0, w * 0.6)]
		var uv: Array[Vector2] = [Vector2(0.4, 0.1), Vector2(1, 0), Vector2(1, 1), Vector2(0.4, 0.9)]
		for i: int in [0, 1, 2, 0, 2, 3]:
			st.set_normal(Vector3.UP)
			st.set_uv(uv[i])
			st.add_vertex(pts[i])
	st.set_material(mat)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = st.commit()
	mm.instance_count = k.n
	for i in int(k.n):
		mm.set_instance_transform(i, Transform3D.IDENTITY)
		mm.set_instance_custom_data(i, Color(randf(), randf(), randf(), randf()))
	var out := MultiMeshInstance3D.new()
	out.multimesh = mm
	out.custom_aabb = AABB(Vector3(-9, -1, -9), Vector3(18, 11, 18))
	out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	out.visibility_range_end = REACH * 1.3
	out.set_meta("kind", kind)
	out.set_meta("alarm", 0.0)
	out.set_meta("amount", 0.0)
	return out
