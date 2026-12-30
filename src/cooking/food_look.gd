class_name FoodLook
extends RefCounted
## Colours and small pieces for prepared food, taken from the item models.

static var _colors: Dictionary[StringName, Color] = {}
static var _chunk: ArrayMesh


## Main colour of an item, from its largest surface.
static func color(id: StringName) -> Color:
	if not _colors.has(id):
		var fixed := {water = Color(0.20, 0.26, 0.27), milk = Color(0.86, 0.80, 0.68), flour = Color(0.86, 0.82, 0.74), salt = Color(0.85, 0.84, 0.80), butter = Color(0.84, 0.70, 0.36), egg = Color(0.86, 0.66, 0.26), grain = Color(0.70, 0.57, 0.34), honeycomb = Color(0.72, 0.45, 0.10), pepper = Color(0.10, 0.08, 0.07),
			carrot = Color(0.72, 0.36, 0.12), turnip = Color(0.80, 0.74, 0.68), wild_onion = Color(0.82, 0.76, 0.62), wild_garlic = Color(0.84, 0.80, 0.70), trout = Color(0.78, 0.62, 0.52), pike = Color(0.80, 0.74, 0.62), cod = Color(0.84, 0.80, 0.72)}
		if fixed.has(String(id)):
			_colors[id] = fixed[String(id)]
		else:
			var n := Items.model(id)
			var mi: MeshInstance3D = n.find_children("*", "MeshInstance3D", true, false)[0]
			var most := -1
			var c := Color(0.5, 0.4, 0.3)
			for i in mi.mesh.get_surface_count():
				var m := mi.get_surface_override_material(i)
				var size: int = (mi.mesh as ArrayMesh).surface_get_array_len(i)
				if m is StandardMaterial3D and size > most:
					most = size
					c = (m as StandardMaterial3D).albedo_color
			n.free()
			_colors[id] = c
	return _colors[id]


## Blend of everything in a pot. Browns with cooking.
static func broth(contents: Array[ItemStack], t: float) -> Color:
	var c := Color(0.30, 0.20, 0.09) * 1.6   # Stock.
	var w := 1.6
	for s in contents:
		var k := s.count * (0.5 if s.def().food == &"water" else (2.2 if s.def().food in [&"dairy", &"berry"] else 0.8))
		c += color(s.id) * k
		w += k
	c /= w
	return c.lerp(Color(0.24, 0.14, 0.07), clampf(t * 0.35, 0.0, 0.5)).lerp(Color(0.02, 0.018, 0.015), smoothstep(1.7, 2.3, t))


## Rough cut piece, about 2 cm.
static func chunk_mesh() -> ArrayMesh:
	if _chunk == null:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var p: Array[Vector3] = []
		for z: float in [-1, 1]:
			for q: Vector2 in [Vector2(-1, -0.7), Vector2(0.8, -1), Vector2(1, 0.75), Vector2(-0.75, 1)]:
				p.append(Vector3(q.x * (1.0 - 0.1 * z), q.y, z * (0.8 + 0.12 * q.x)) * 0.011)
		for f: Array in [[0, 3, 2, 1], [4, 5, 6, 7], [0, 1, 5, 4], [1, 2, 6, 5], [2, 3, 7, 6], [3, 0, 4, 7]]:
			for i: int in [0, 2, 1, 0, 3, 2]:
				st.set_smooth_group(-1)
				st.add_vertex(p[f[i]])
		st.generate_normals()
		_chunk = st.commit()
	return _chunk


static func pieces(col: Color, n: int, spread: Vector3, seed_value: int, size := 1.0) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = chunk_mesh()
	mm.instance_count = n
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	for i in n:
		var r := sqrt(rng.randf())
		var a := rng.randf() * TAU
		var b := Basis.from_euler(Vector3(rng.randf() * TAU, rng.randf() * TAU, rng.randf() * TAU)).scaled(Vector3.ONE * size * rng.randf_range(0.7, 1.3))
		mm.set_instance_transform(i, Transform3D(b, Vector3(cos(a) * r * spread.x, (1.0 - r) * spread.y * rng.randf_range(0.5, 1.0), sin(a) * r * spread.z)))
		mm.set_instance_color(i, col * rng.randf_range(0.75, 1.15))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = material()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


static var _mat: StandardMaterial3D

static func material() -> StandardMaterial3D:
	if _mat == null:
		_mat = StandardMaterial3D.new()
		_mat.vertex_color_use_as_albedo = true
		_mat.vertex_color_is_srgb = true
		_mat.roughness = 0.5
		_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return _mat
