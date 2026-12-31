class_name VegetationStreamer
extends Node3D
## Streams everything that grows or lies around, in three rings that share one deterministic placement function:
##   far tiles (256 m)   one MultiMesh of tree impostors each, out to `tree_range`
##   chunks (64 m)       real trees, bushes, rocks and their collision
##   grass cells (32 m)  dense tufts right around the player
## Objects removed by the player are looked up in WorldChanges, so they stay gone after a reload.

const CHUNK := 64.0
const TILE := 256.0
const GRASS_CELL := 32.0
const SLOT := 6.4                ## Tree candidate spacing: 10 x 10 slots per chunk.
const CHUNK_RING := 4
const BODY_RANGE := 90.0
const SNOW_LINE := 285.0         ## Nothing green grows above this height.

var tree_range := 1900.0
var grass_range := 78.0
var grass_amount := 1.0
var tree_distance := 100.0       ## Real tree meshes up to here, impostors beyond.
var data: WorldData
var changes: WorldChanges

var _jobs := JobQueue.new()
var _tiles: Dictionary[Vector2i, Node3D] = {}
var _chunks: Dictionary[Vector2i, Dictionary] = {}
var _grass: Dictionary[Vector2i, Node3D] = {}
var _pending: Dictionary[Vector3i, bool] = {}
var _focus := Vector2.ZERO
var _timer := 0.0
var _forest := FastNoiseLite.new()
var _atlas_mat: ShaderMaterial
var _quad: ArrayMesh
var _biomes: Array[BiomeDef]
var _tree_index: Dictionary[StringName, int] = {}
var _grass_meshes: Dictionary[StringName, Mesh] = {}
var _redo: Array[Vector3] = []    ## x, z, radius to build again
var _clear: Array[Vector3] = []   ## x, z, radius kept free of trees


func setup(world: WorldData, world_changes: WorldChanges) -> void:
	data = world
	changes = world_changes
	_biomes = Biomes.all()
	_forest.seed = world.world_seed + 77
	_forest.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_forest.frequency = 1.0 / 130.0
	_forest.fractal_octaves = 3
	for i in VegetationLibrary.TREE_IDS.size():
		_tree_index[VegetationLibrary.TREE_IDS[i]] = i
	for p in world.pois:
		_clear.append(Vector3(p.x, p.z, WildPlaces.clearing(p.type)))
	_atlas_mat = ShaderMaterial.new()
	_atlas_mat.shader = load("res://shaders/impostor.gdshader")
	_atlas_mat.set_shader_parameter("atlas", load("res://assets/textures/tree_atlas.png"))
	_atlas_mat.set_shader_parameter("columns", float(VegetationLibrary.TREE_IDS.size()))
	_quad = ArrayMesh.new()
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3(-0.5, 0, 0), Vector3(0.5, 0, 0), Vector3(0.5, 1, 0), Vector3(-0.5, 1, 0)])
	a[Mesh.ARRAY_NORMAL] = PackedVector3Array([Vector3.BACK, Vector3.BACK, Vector3.BACK, Vector3.BACK])
	a[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)])
	a[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 2, 1, 0, 3, 2])
	_quad.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	_quad.surface_set_material(0, _atlas_mat)
	var ground_ids := {}
	for b in _biomes:
		for id in b.grass:
			ground_ids[id] = true
	for id: StringName in ground_ids:
		var m: Mesh = VegetationLibrary.mesh(id).duplicate()
		var mat: ShaderMaterial = m.surface_get_material(0).duplicate()
		mat.set_shader_parameter("fade_distance", grass_range)
		m.surface_set_material(0, mat)
		_grass_meshes[id] = m


func set_focus(p: Vector3) -> void:
	_focus = Vector2(p.x, p.z)


func is_settled() -> bool:
	return _pending.is_empty() and not _chunks.is_empty()


func loaded_count() -> int:
	return _chunks.size()


func _process(delta: float) -> void:
	if data == null:
		return
	_jobs.pump(2500)
	_timer -= delta
	if _timer <= 0.0:
		_timer = 0.2
		refresh()
		_redo = _redo.filter(func(e: Vector3) -> bool: return not _redo_now(e))


func _exit_tree() -> void:
	_jobs.shutdown()


func refresh() -> void:
	_ring(_tiles, 0, TILE, tree_range, func(k: Vector2i) -> void: _tiles[k].queue_free(), _build_tile, _finish_tile)
	_ring(_chunks, 1, CHUNK, CHUNK * CHUNK_RING, _drop_chunk, _build_chunk, _finish_chunk)
	_ring(_grass, 2, GRASS_CELL, grass_range, func(k: Vector2i) -> void: _grass[k].queue_free(), _build_grass, _finish_grass)
	for k in _chunks:
		_update_body(k)


## Builds everything around a point again: a tree was felled, a house put up or taken down.
func redo(c: Vector2, r: float) -> void:
	_redo.append(Vector3(c.x, c.y, r))


func _redo_now(e: Vector3) -> bool:
	var done_all := true
	for ring: Array in [[_tiles, 0, TILE, _build_tile, _finish_tile], [_chunks, 1, CHUNK, _build_chunk, _finish_chunk], [_grass, 2, GRASS_CELL, _build_grass, _finish_grass]]:
		var store: Dictionary = ring[0]
		var size: float = ring[2]
		for z in range(floori((e.y - e.z) / size), floori((e.y + e.z) / size) + 1):
			for x in range(floori((e.x - e.z) / size), floori((e.x + e.z) / size) + 1):
				if _pending.has(Vector3i(x, z, ring[1])):
					done_all = false
	if not done_all:
		return false   # Older jobs are still running there; ask again soon.
	for ring: Array in [[_tiles, 0, TILE, _build_tile, _finish_tile], [_chunks, 1, CHUNK, _build_chunk, _finish_chunk], [_grass, 2, GRASS_CELL, _build_grass, _finish_grass]]:
		var store: Dictionary = ring[0]
		var size: float = ring[2]
		for z in range(floori((e.y - e.z) / size), floori((e.y + e.z) / size) + 1):
			for x in range(floori((e.x - e.z) / size), floori((e.x + e.z) / size) + 1):
				var k := Vector2i(x, z)
				if not store.has(k):
					continue
				var id := Vector3i(x, z, ring[1])
				_pending[id] = true
				_jobs.add(0.0, ring[3].bind(k), func(res: Variant) -> void:
					_pending.erase(id)
					if store.has(k):
						(store[k].node if ring[1] == 1 else store[k]).queue_free()
						store.erase(k)
					ring[4].call(res, k))
	return true


## A single tree as a node, for the moment it falls.
func trees_model(t: Dictionary) -> Node3D:
	var list := trees_in_chunk(t.chunk)
	for q in range(0, list.size(), 8):
		if int(list[q + 7]) == t.slot:
			var buf := PackedFloat32Array()
			var c := list[q + 6] * 0.5
			_put(buf, Transform3D(Basis(Vector3.UP, list[q + 4]).scaled(Vector3.ONE * list[q + 5]), Vector3.ZERO), Color(c, c, c, 1.0))
			return _multimesh(VegetationLibrary.mesh(VegetationLibrary.TREE_IDS[int(list[q])]), buf, AABB(Vector3(-20, -1, -20), Vector3(40, 45, 40)))
	return null


func _cell_distance(k: Vector2i, size: float) -> float:
	var dx := maxf(maxf(k.x * size - _focus.x, _focus.x - (k.x + 1) * size), 0.0)
	var dz := maxf(maxf(k.y * size - _focus.y, _focus.y - (k.y + 1) * size), 0.0)
	return sqrt(dx * dx + dz * dz)


## Generic load/unload logic for one ring; each cell is requested at most once.
func _ring(store: Dictionary, layer: int, size: float, reach: float, drop: Callable, build: Callable, done: Callable) -> void:
	for k: Vector2i in store.keys():
		if _cell_distance(k, size) > reach + size * 0.6:
			drop.call(k)
			store.erase(k)
	var c := Vector2i(floori(_focus.x / size), floori(_focus.y / size))
	var r := ceili(reach / size)
	var limit := WorldData.HALF / size
	for z in range(c.y - r, c.y + r + 1):
		for x in range(c.x - r, c.x + r + 1):
			var k := Vector2i(x, z)
			var id := Vector3i(x, z, layer)
			if x < -limit or z < -limit or x >= limit or z >= limit or store.has(k) or _pending.has(id):
				continue
			var d := _cell_distance(k, size)
			if d <= reach:
				_pending[id] = true
				_jobs.add(d + [120.0, 0.0, 10.0][layer], build.bind(k), func(res: Variant) -> void:
					_pending.erase(id)
					done.call(res, k))


# ---------------------------------------------------------------- placement (worker threads)

## Deterministic list of trees in a 64 m chunk: [index, x, y, z, yaw, scale, brightness, slot] per tree.
func trees_in_chunk(k: Vector2i) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([data.world_seed, k.x, k.y, 1])
	var ox := k.x * CHUNK
	var oz := k.y * CHUNK
	var removed := changes.removed_in(k)
	var near_clear := _clear_near(ox + 32.0, oz + 32.0, 110.0)
	var glades := data.glades.filter(func(g: Vector3) -> bool: return absf(g.x - ox - 32.0) < 90.0 + g.z and absf(g.y - oz - 32.0) < 90.0 + g.z)
	for slot in 100:
		# Always draw the same amount of random numbers so one rejected tree never shifts the others.
		var x := ox + (slot % 10 + rng.randf()) * SLOT
		var z := oz + (slot / 10 + rng.randf()) * SLOT
		var chance := rng.randf()
		var pick := rng.randf()
		var yaw := rng.randf() * TAU
		var sz := rng.randf()
		var br := rng.randf()
		var edge := (rng.randf() - 0.5) * 0.3
		if removed.has(slot):
			continue
		var b := _pick_biome(x, z, edge)
		var def := _biomes[b]
		if def.trees.is_empty() or chance > def.tree_density:
			continue
		# Groves and clearings; young trees fill the margin between the two.
		var grove := smoothstep(-0.28, 0.22, _forest.get_noise_2d(x, z)) * smoothstep(-0.52, -0.30, _forest.get_noise_2d(z * 2.7 + 900.0, x * 2.7))
		var full := def.tree_density * lerpf(1.0, grove, def.tree_clumping)
		var young := chance > full * 0.86
		if chance > full * 1.22 + (0.03 if young and grove > 0.05 else 0.0) or _blocked(near_clear, x, z) or data.road_distance_at(x, z) < 4.6:
			continue
		if data.rim_at(x, z) > 90.0:
			continue
		if not glades.is_empty() and _in_glade(glades, x, z):
			continue
		var y := data.height_at(x, z)
		if y < (0.15 if b == WorldData.Biome.SWAMP else 3.4) or y > 430.0:
			continue
		if b == WorldData.Biome.MOUNTAIN and chance > def.tree_density * smoothstep(330.0, 150.0, y):
			continue
		var lake := data.lake_at(x, z)
		if lake >= 0 and data.lakes[lake].level > y - 0.3:
			continue
		var riv := data.river_at(x, z)
		if riv.x < riv.z + 2.5 or data.normal_at(x, z, 1.5).y < 0.80:
			continue
		# Kinds stand together: a slow noise leads the choice. Banks belong to young and slender trees.
		var stand := clampf(_forest.get_noise_2d(x * 0.55 - 3100.0, z * 0.55 + 1700.0) * 1.1 + 0.5, 0.0, 0.999)
		var bank := riv.x < riv.z + 13.0
		var id := _weighted(def.edge_trees if (young or (bank and pick < 0.7)) and not def.edge_trees.is_empty() else def.trees, fmod(pick, 0.7) / 0.7 if bank else lerpf(pick, stand, 0.62))
		out.append_array([_tree_index[id], x, y - 0.15, z, yaw, lerpf(def.tree_scale.x, def.tree_scale.y, sz), 0.78 + br * 0.4, slot])
	return out


## Dominant biome with a noisy border, so forests interlock instead of ending on a line.
func _pick_biome(x: float, z: float, jitter: float) -> int:
	var best := 0
	var bw := -1.0
	for b in WorldData.LAND_BIOMES:
		var w := data.biome_weight(x, z, b)
		if w > 0.02:
			w += jitter * (1.0 if b % 2 == 0 else -1.0)
			if w > bw:
				bw = w
				best = b
	return best


func _clear_near(x: float, z: float, r: float) -> Array[Vector3]:
	return _clear.filter(func(c: Vector3) -> bool: return absf(c.x - x) < r + c.z and absf(c.y - z) < r + c.z)


func _blocked(list: Array[Vector3], x: float, z: float) -> bool:
	for c in list:
		if (c.x - x) * (c.x - x) + (c.y - z) * (c.y - z) < c.z * c.z:
			return true
	return false


## Glades have a wandering edge.
func _in_glade(glades: Array[Vector3], x: float, z: float) -> bool:
	for g in glades:
		if Vector2(g.x - x, g.y - z).length() < g.z * (1.0 + 0.45 * _forest.get_noise_2d(x * 2.1, z * 2.1)):
			return true
	return false


func _weighted(d: Dictionary[StringName, float], t: float) -> StringName:
	var total := 0.0
	for k in d:
		total += d[k]
	t *= total
	for k in d:
		t -= d[k]
		if t <= 0.0:
			return k
	return d.keys()[0]


static func _put(buf: PackedFloat32Array, t: Transform3D, custom: Color) -> void:
	var b := t.basis
	var o := t.origin
	buf.append_array([b.x.x, b.y.x, b.z.x, o.x, b.x.y, b.y.y, b.z.y, o.y, b.x.z, b.y.z, b.z.z, o.z, custom.r, custom.g, custom.b, custom.a])


# ---------------------------------------------------------------- far tiles

func _build_tile(k: Vector2i) -> Dictionary:
	var buf := PackedFloat32Array()
	var origin := Vector3(k.x * TILE, 0.0, k.y * TILE)
	var lo := INF
	var hi := -INF
	for j in 4:
		for i in 4:
			var t := trees_in_chunk(Vector2i(k.x * 4 + i, k.y * 4 + j))
			for q in range(0, t.size(), 8):
				var def: Dictionary = VegetationLibrary.TREES[VegetationLibrary.TREE_IDS[int(t[q])]]
				lo = minf(lo, t[q + 2])
				hi = maxf(hi, t[q + 2] + def.h * t[q + 5])
				_put(buf, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * t[q + 5]), Vector3(t[q + 1], t[q + 2], t[q + 3]) - origin), Color(t[q], def.w, def.h, t[q + 6]))
	return {buf = buf, aabb = AABB(Vector3(-16, lo - 1.0, -16), Vector3(TILE + 32, hi - lo + 2.0, TILE + 32)) if not buf.is_empty() else AABB()}


func _finish_tile(r: Dictionary, k: Vector2i) -> void:
	var holder := Node3D.new()
	holder.position = Vector3(k.x * TILE, 0.0, k.y * TILE)
	if not r.buf.is_empty():
		var mmi := _multimesh(_quad, r.buf, r.aabb)
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(mmi)
	add_child(holder)
	_tiles[k] = holder


func _multimesh(mesh: Mesh, buf: PackedFloat32Array, aabb: AABB) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = buf.size() / 16
	mm.buffer = buf
	mm.custom_aabb = aabb
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	return mmi


# ---------------------------------------------------------------- chunks

func _build_chunk(k: Vector2i) -> Dictionary:
	var origin := Vector3(k.x * CHUNK, 0.0, k.y * CHUNK)
	var bufs: Dictionary[StringName, PackedFloat32Array] = {}
	var solids: Array[Array] = []   # [id, Transform3D]
	var lo := INF
	var hi := -INF
	var t := trees_in_chunk(k)
	for q in range(0, t.size(), 8):
		var id := VegetationLibrary.TREE_IDS[int(t[q])]
		var xf := Transform3D(Basis(Vector3.UP, t[q + 4]).scaled(Vector3.ONE * t[q + 5]), Vector3(t[q + 1], t[q + 2], t[q + 3]) - origin)
		if not bufs.has(id):
			bufs[id] = PackedFloat32Array()
		var c := t[q + 6] * 0.5
		_put(bufs[id], xf, Color(c, c, c, 1.0))
		solids.append([id, xf.translated_local(Vector3(0, 3.6, 0))])
		lo = minf(lo, t[q + 2])
		hi = maxf(hi, t[q + 2] + 36.0 * t[q + 5])
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([data.world_seed, k.x, k.y, 2])
	var near_clear := _clear_near(origin.x + 32.0, origin.z + 32.0, 110.0)
	var floors := Footprints.near(origin.x + 32.0, origin.z + 32.0, 48.0)
	var centre := data.biome_at(origin.x + 32.0, origin.z + 32.0)
	for b in _biomes.size():
		var def := _biomes[b]
		if def.undergrowth.is_empty() or (b < 8 and data.biome_weight(origin.x + 32.0, origin.z + 32.0, b) < 0.03 and data.biome_weight(origin.x, origin.z, b) < 0.03 and data.biome_weight(origin.x + 64.0, origin.z + 64.0, b) < 0.03):
			continue
		for id: StringName in def.undergrowth:
			var prop: Dictionary = VegetationLibrary.PROPS[id]
			var count := def.undergrowth[id] * (1.0 if prop.get("solid", false) or prop.get("group", 1) > 1 else 1.45)
			var salt := float(hash(id) % 5000)
			var n := int(count) + (1 if rng.randf() < count - floorf(count) else 0)
			var group: int = prop.get("group", 1)
			var hub := Vector2.ZERO
			var solid: bool = prop.get("solid", false)
			for i in n:
				var x := origin.x + rng.randf() * CHUNK
				var z := origin.z + rng.randf() * CHUNK
				if group > 1:
					if i % group == 0:
						hub = Vector2(x, z)
					else:
						x = clampf(hub.x + rng.randfn(0.0, 0.5) * prop.radius, origin.x, origin.x + CHUNK)
						z = clampf(hub.y + rng.randfn(0.0, 0.5) * prop.radius, origin.z, origin.z + CHUNK)
				var yaw := rng.randf() * TAU
				var s := lerpf(prop.scale.x, prop.scale.y, pow(rng.randf(), 1.6))
				var br := 0.40 + rng.randf() * 0.2
				var keep := rng.randf()
				if b < 8 and keep > data.biome_weight(x, z, b):
					continue
				# Undergrowth comes in carpets with bare floor between, every kind in its own places.
				if not solid and group == 1 and not prop.get("water", false) and br * 5.0 - 2.0 > smoothstep(-0.30, 0.16, _forest.get_noise_2d(x * 1.9 + salt, z * 1.9 - salt)):
					continue
				var y := data.height_at(x, z)
				if b == WorldData.Biome.COAST and (y > 3.4 or y < -4.0 or centre == WorldData.Biome.SWAMP):
					continue
				if prop.get("water", false):
					# Floats: needs still, shallow, unfrozen water.
					var surface := data.water_level_at(x, z, y)
					if surface - y < 0.35 or surface - y > 3.0 or data.river_at(x, z).x < 30.0:
						continue
					if not bufs.has(id):
						bufs[id] = PackedFloat32Array()
					_put(bufs[id], Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * s), Vector3(x, surface + 0.015, z) - origin), Color(br, br, br, 1.0))
					lo = minf(lo, surface - 1.0)
					hi = maxf(hi, surface + 1.0)
					continue
				if b < 8 and y < (-0.7 if id == &"reed_a" else 0.2 if b == WorldData.Biome.SWAMP else 3.0):
					continue
				if y > SNOW_LINE and not (solid or id == &"pebbles_a"):
					continue
				if data.road_distance_at(x, z) < (4.2 if solid else 2.6):
					continue
				if id == &"reed_a" and y > 0.9:
					continue
				var lake := data.lake_at(x, z)
				if (lake >= 0 and data.lakes[lake].level > y) or _blocked(near_clear, x, z) or Footprints.covers(floors, x, z):
					continue
				var riv := data.river_at(x, z)
				if riv.x < riv.z + (0.5 if not solid else 2.0):
					continue
				var nor := data.normal_at(x, z, 1.0)
				if nor.y < (0.62 if solid else 0.78):
					continue
				var basis := Basis(Vector3.UP, yaw)
				if prop.get("align", false) and nor.y < 0.9999:
					basis = Basis(Quaternion(Vector3.UP, nor)) * basis
				var xf := Transform3D(basis.scaled(Vector3.ONE * s), Vector3(x, y - prop.get("sink", 0.04) * s, z) - origin)
				if not bufs.has(id):
					bufs[id] = PackedFloat32Array()
				_put(bufs[id], xf, Color(br, br, br, 1.0))
				if solid and s > 0.45:
					solids.append([id, xf])
				lo = minf(lo, y - 2.0)
				hi = maxf(hi, y + 14.0 * s)
	return {bufs = bufs, solids = solids, aabb = AABB(Vector3(-14, lo - 1.0, -14), Vector3(CHUNK + 28, hi - lo + 2.0, CHUNK + 28)) if hi > lo else AABB()}


func _finish_chunk(r: Dictionary, k: Vector2i) -> void:
	var holder := Node3D.new()
	holder.position = Vector3(k.x * CHUNK, 0.0, k.y * CHUNK)
	for id: StringName in r.bufs:
		var mmi := _multimesh(VegetationLibrary.mesh(id), r.bufs[id], r.aabb)
		if VegetationLibrary.PROPS.has(id):
			var reach: float = VegetationLibrary.PROPS[id].range
			mmi.visibility_range_end = reach + 45.0
			if reach < 100.0:
				mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		else:
			mmi.visibility_range_end = tree_distance + 62.0   # Impostors take over inside the shader before this.
		holder.add_child(mmi)
	add_child(holder)
	_chunks[k] = {node = holder, solids = r.solids, body = null}
	_update_body(k)


func _update_body(k: Vector2i) -> void:
	var c := _chunks[k]
	var d := _cell_distance(k, CHUNK)
	if d < BODY_RANGE and c.body == null and not c.solids.is_empty():
		var body := StaticBody3D.new()
		body.collision_layer = 1 | 4
		for s: Array in c.solids:
			var owner_id := body.create_shape_owner(body)
			body.shape_owner_set_transform(owner_id, s[1])
			body.shape_owner_add_shape(owner_id, VegetationLibrary.shape(s[0]))
		c.node.add_child(body)
		c.body = body
	elif d > BODY_RANGE + 40.0 and c.body != null:
		c.body.queue_free()
		c.body = null


func _drop_chunk(k: Vector2i) -> void:
	_chunks[k].node.queue_free()


# ---------------------------------------------------------------- grass

func _build_grass(k: Vector2i) -> Dictionary:
	var origin := Vector3(k.x * GRASS_CELL, 0.0, k.y * GRASS_CELL)
	var bufs: Dictionary[StringName, PackedFloat32Array] = {}
	const N := 33
	var h := data.fill_heights(origin.x, origin.z, 1.0, N)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([data.world_seed, k.x, k.y, 3])
	var near_clear := _clear_near(origin.x + 16.0, origin.z + 16.0, 60.0)
	var floors := Footprints.near(origin.x + 16.0, origin.z + 16.0, 24.0)
	var lo := INF
	var hi := -INF
	var count := int(3300 * grass_amount)
	var weights := PackedFloat32Array()
	for b in WorldData.LAND_BIOMES:
		weights.append(data.biome_weight(origin.x + 16.0, origin.z + 16.0, b))
	for i in count:
		var lx := rng.randf() * 31.99
		var lz := rng.randf() * 31.99
		var chance := rng.randf()
		var pick := rng.randf()
		var yaw := rng.randf() * TAU
		var s := rng.randf_range(0.5, 1.0)
		var br := rng.randf_range(0.38, 0.58)
		var bpick := rng.randf()
		var ix := int(lx)
		var iz := int(lz)
		var o := iz * N + ix
		var y := lerpf(lerpf(h[o], h[o + 1], lx - ix), lerpf(h[o + N], h[o + N + 1], lx - ix), lz - iz)
		var b := 0
		for q in weights.size():
			bpick -= weights[q]
			if bpick <= 0.0:
				b = q
				break
		var def := _biomes[b]
		var x := origin.x + lx
		var z := origin.z + lz
		var patch := smoothstep(-0.35, 0.25, _forest.get_noise_2d(x * 5.0, z * 5.0))
		if chance > def.grass_density * lerpf(0.25, 1.0, patch):
			continue
		if y < (0.05 if b == WorldData.Biome.SWAMP else 2.6) or absf(h[o] - h[o + 1]) + absf(h[o] - h[o + N]) > 0.85 or y > SNOW_LINE:
			continue
		var lake := data.lake_at(x, z)
		if lake >= 0 and data.lakes[lake].level > y:
			continue
		var riv := data.river_at(x, z)
		if riv.x < riv.z + 0.8:
			continue
		for c in near_clear:
			var d := Vector2(c.x - x, c.y - z).length()
			if c.z > 50.0 and d < 40.0 + patch * 30.0:
				y = -INF
		if y == -INF:
			continue
		if data.road_distance_at(x, z) < 1.5 + patch * 0.9 or Footprints.covers(floors, x, z):
			continue
		# Slow noise steers the choice, so flowers and long grass grow in drifts instead of an even mix.
		var drift := clampf(_forest.get_noise_2d(x * 2.3 + 400.0, z * 2.3) * 0.95 + 0.5, 0.0, 0.999)
		var id := _weighted(def.grass, lerpf(pick, drift, 0.72))
		if id == &"reed_a" and y > 0.8:
			id = &"drygrass_a"
		if id == &"reed_a":
			s *= 0.8
		if not bufs.has(id):
			bufs[id] = PackedFloat32Array()
		var tint := def.grass_tint
		_put(bufs[id], Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3(s, s * rng.randf_range(0.8, 1.25), s)), Vector3(lx, y, lz)), Color(tint.r * br, tint.g * br, tint.b * br, 1.0))
		lo = minf(lo, y)
		hi = maxf(hi, y)
	return {bufs = bufs, aabb = AABB(Vector3(-1, lo - 1.0, -1), Vector3(GRASS_CELL + 2, hi - lo + 4.0, GRASS_CELL + 2)) if hi > lo else AABB(Vector3.ZERO, Vector3.ONE)}


func _finish_grass(r: Dictionary, k: Vector2i) -> void:
	var holder := Node3D.new()
	holder.position = Vector3(k.x * GRASS_CELL, 0.0, k.y * GRASS_CELL)
	for id: StringName in r.bufs:
		var mmi := _multimesh(_grass_meshes[id], r.bufs[id], r.aabb)
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(mmi)
	add_child(holder)
	_grass[k] = holder
