class_name WaterSystem
extends Node3D
## Ocean surface that follows the player, plus static meshes for every lake and river.
## Frozen water uses the ice material and gets collision so it can be walked on.

const RINGS := 46
const SPOKES := 96

var data: WorldData
var _ocean: MeshInstance3D
var _ocean_mat: ShaderMaterial
var _last := Vector2(INF, INF)


func setup(world: WorldData, biome_b: Texture2D) -> void:
	data = world
	_ocean_mat = _material(biome_b, true, false)
	var lake_mat := _material(biome_b, false, false)
	var river_mat := _material(biome_b, false, true)
	var ice := ShaderMaterial.new()
	ice.shader = load("res://shaders/ice.gdshader")
	ice.set_shader_parameter("noise_tex", load("res://assets/textures/noise_rgb.png"))
	ice.set_shader_parameter("normal_tex", load("res://assets/textures/water_normal.png"))
	_ocean = MeshInstance3D.new()
	_ocean.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ocean.extra_cull_margin = 200.0
	add_child(_ocean)
	_build_lakes(lake_mat, ice)
	_build_rivers(river_mat, ice)


func set_focus(p: Vector3) -> void:
	var c := Vector2(p.x, p.z).snappedf(24.0)
	if c != _last:
		_last = c
		_update_ocean(c)


func _material(biome_b: Texture2D, ocean: bool, river: bool) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/water.gdshader")
	m.set_shader_parameter("normal_tex", load("res://assets/textures/water_normal.png"))
	m.set_shader_parameter("noise_tex", load("res://assets/textures/noise_rgb.png"))
	m.set_shader_parameter("biome_b", biome_b)
	m.set_shader_parameter("is_ocean", ocean)
	m.set_shader_parameter("is_river", river)
	return m


## Radial grid: dense near the player, reaching past the horizon. Vertex colour stores open-water depth.
func _update_ocean(c: Vector2) -> void:
	var pos := PackedVector3Array()
	var nor := PackedVector3Array()
	var col := PackedColorArray()
	var uv := PackedVector2Array()
	for r in RINGS + 1:
		var t := float(r) / RINGS
		var rad := 260.0 * t + 11000.0 * pow(t, 7.0)
		for s in SPOKES:
			var a := s * TAU / SPOKES
			var p := Vector2(cos(a), sin(a)) * rad
			var w := c + p
			var depth := 40.0
			if absf(w.x) < WorldData.HALF and absf(w.y) < WorldData.HALF:
				depth = -data.height[data._cell(w.x, w.y)]
			pos.append(Vector3(p.x, 0.0, p.y))
			nor.append(Vector3.UP)
			uv.append(p * 0.05)
			col.append(Color(smoothstep(1.0, 14.0, depth) * smoothstep(1500.0, 500.0, rad), 0, 0))
	var idx := PackedInt32Array()
	for r in RINGS:
		for s in SPOKES:
			var a := r * SPOKES + s
			var b := r * SPOKES + (s + 1) % SPOKES
			idx.append_array([a, a + SPOKES, b, b, a + SPOKES, b + SPOKES])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = pos
	arr[Mesh.ARRAY_NORMAL] = nor
	arr[Mesh.ARRAY_COLOR] = col
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	m.surface_set_material(0, _ocean_mat)
	_ocean.mesh = m
	_ocean.position = Vector3(c.x, WorldData.SEA_LEVEL, c.y)


func _build_lakes(water: Material, ice: Material) -> void:
	var cells: Array[PackedInt32Array] = []
	cells.resize(data.lakes.size())
	for i in cells.size():
		cells[i] = PackedInt32Array()
	for i in data.lake_id.size():
		if data.lake_id[i] >= 0:
			cells[data.lake_id[i]].append(i)
	for id in cells.size():
		var lake := data.lakes[id]
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.set_normal(Vector3.UP)
		var half := WorldData.CELL * 0.5
		for i in cells[id]:
			var x: float = i % WorldData.GRID * WorldData.CELL - WorldData.HALF - lake.cx
			var z: float = i / WorldData.GRID * WorldData.CELL - WorldData.HALF - lake.cz
			for q: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				var v := Vector3(x + q.x * half, 0.0, z + q.y * half)
				st.set_uv(Vector2(v.x, v.z) * 0.05)
				st.set_normal(Vector3.UP)
				st.add_vertex(v)
		st.index()
		_place(st.commit(), Vector3(lake.cx, lake.level, lake.cz), ice if lake.frozen else water, lake.frozen, 3500.0)


## Rivers are ribbons a little wider than the channel; the banks cut the edge.
func _build_rivers(water: Material, ice: Material) -> void:
	for line in data.rivers:
		var points := line.size() / 4
		var start := 0
		while start < points - 1:
			var frozen := data.is_frozen(line[start * 4], line[start * 4 + 1])
			var end := start + 1
			while end < points - 1 and end - start < 48 and data.is_frozen(line[end * 4], line[end * 4 + 1]) == frozen:
				end += 1
			_river_piece(line, start, end, ice if frozen else water, frozen)
			start = end


func _river_piece(line: PackedFloat32Array, a: int, b: int, mat: Material, frozen: bool) -> void:
	var o := Vector3(line[a * 4], line[a * 4 + 2], line[a * 4 + 1])
	var last := line.size() / 4 - 1
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var dist := a * 11.0
	for i in range(a, b + 1):
		var p := Vector3(line[i * 4], line[i * 4 + 2], line[i * 4 + 1])
		var i0 := maxi(i - 1, 0) * 4
		var i1 := mini(i + 1, last) * 4
		var dir := Vector3(line[i1] - line[i0], line[i1 + 2] - line[i0 + 2], line[i1 + 1] - line[i0 + 1]).normalized()
		var side := dir.cross(Vector3.UP).normalized() * (line[i * 4 + 3] + 1.1)
		var n := side.cross(dir).normalized()
		if i > a:
			dist += 11.0
		for s: float in [-1.0, 0.0, 1.0]:
			st.set_normal(n)
			st.set_uv(Vector2(s * line[i * 4 + 3] * 0.12, dist * 0.55))
			st.add_vertex(p + side * s - o)
	for i in b - a:
		for s in 2:
			var q := i * 3 + s
			for v: int in [q, q + 3, q + 1, q + 1, q + 3, q + 4]:
				st.add_index(v)
	_place(st.commit(), o, mat, frozen, 2600.0)


func _place(mesh: ArrayMesh, at: Vector3, mat: Material, solid: bool, reach: float) -> void:
	mesh.surface_set_material(0, mat)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = at
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = reach
	add_child(mi)
	if solid:
		var body := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var shape := ConcavePolygonShape3D.new()
		shape.set_faces(mesh.get_faces())
		shape.backface_collision = true
		cs.shape = shape
		body.add_child(cs)
		mi.add_child(body)
