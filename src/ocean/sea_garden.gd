class_name SeaGarden
extends Node3D
## Growth on the sea floor in square patches around the player: kelp woods, seagrass, corals, sponges, reefs and rock needles.
## Plants are MultiMeshes, one per kind and patch. What can be gathered lies between them as single pickups.

const SIZE := 40.0
const RINGS := 2                   ## Patches in each direction.
## model: [shallowest, deepest, tries per patch, share of the floor it covers (0..1), least size, largest size, draw distance]
const PLANTS := {
	kelp_a = [10.0, 25.0, 34, 0.42, 0.65, 1.15, 78.0], kelp_b = [5.0, 14.0, 24, 0.40, 0.7, 1.2, 70.0], seagrass = [1.4, 11.0, 150, 0.45, 0.7, 1.5, 44.0], coral_fan = [9.0, 46.0, 26, 0.38, 0.8, 1.9, 52.0],
	coral_horn = [4.0, 26.0, 34, 0.38, 0.8, 1.9, 56.0], sponge = [8.0, 80.0, 18, 0.45, 0.7, 1.7, 48.0], anemone = [2.0, 34.0, 16, 0.5, 0.8, 1.8, 34.0], starfish = [1.0, 22.0, 8, 0.7, 0.8, 1.5, 24.0],
	rock_c = [1.0, 100.0, 9, 0.7, 0.8, 2.4, 80.0], pebbles_a = [1.0, 100.0, 9, 0.7, 0.8, 1.6, 36.0],
}
## id: [shallowest, deepest, chance per try]
const FINDS := {kelp = [4.0, 24.0, 0.6], sea_sponge = [9.0, 60.0, 0.26], red_coral = [10.0, 46.0, 0.2], seashell = [1.0, 14.0, 0.25], brimglass = [46.0, 100.0, 0.08]}

static var _meshes: Dictionary[StringName, Mesh] = {}

var game: Gameplay
var data: WorldData
var _live: Dictionary[Vector2i, Node3D] = {}
var _noise := FastNoiseLite.new()


func setup(g: Gameplay) -> void:
	game = g
	data = g.world.data
	_noise.seed = data.world_seed % 100003
	_noise.frequency = 1.0 / 46.0
	_noise.fractal_octaves = 2


static func mesh_of(id: StringName) -> Mesh:
	if not _meshes.has(id):
		var src: Node3D = (load(ModelSpawner.path_of(id)) as PackedScene).instantiate()
		var mi: MeshInstance3D = src.find_children("*", "MeshInstance3D", true, false)[0]
		var m: Mesh = mi.mesh.duplicate()
		for i in m.get_surface_count():
			m.surface_set_material(i, MaterialLibrary.get_material(mi.mesh.surface_get_material(i).resource_name))
		_meshes[id] = m
		src.free()
	return _meshes[id]


## Brings the patches around a point in and drops the others. One new patch per call, all of them behind a loading screen.
func follow(p: Vector3) -> void:
	var c := Vector2i(floori(p.x / SIZE), floori(p.z / SIZE))
	for k: Vector2i in _live.keys():
		if maxi(absi(k.x - c.x), absi(k.y - c.y)) > RINGS + 1:
			_live[k].queue_free()
			_live.erase(k)
	for ring in RINGS + 1:
		for z in range(c.y - ring, c.y + ring + 1):
			for x in range(c.x - ring, c.x + ring + 1):
				var k := Vector2i(x, z)
				if maxi(absi(x - c.x), absi(z - c.y)) == ring and not _live.has(k):
					_live[k] = _grow(k)
					add_child(_live[k])
					if not JobQueue.hurry:
						return


func clear() -> void:
	for k: Vector2i in _live.keys():
		_live[k].queue_free()
	_live.clear()


func settled(p: Vector3) -> bool:
	return _live.has(Vector2i(floori(p.x / SIZE), floori(p.z / SIZE))) and _live.size() >= (RINGS * 2 + 1) ** 2


func _grow(k: Vector2i) -> Node3D:
	var root := Node3D.new()
	root.position = Vector3((k.x + 0.5) * SIZE, 0, (k.y + 0.5) * SIZE)
	var mid := SeaFloor.depth_at(data, root.position.x, root.position.z)
	if mid <= 0.0 and SeaFloor.depth_at(data, root.position.x + SIZE * 0.5, root.position.z) <= 0.0 and SeaFloor.depth_at(data, root.position.x, root.position.z + SIZE * 0.5) <= 0.0:
		return root
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([data.world_seed, k, "sea garden"])
	var n := 0
	for id: String in PLANTS:
		n += 1
		var d: Array = PLANTS[id]
		var spots: Array[Transform3D] = []
		for i in int(d[2]):
			var x := rng.randf_range(-0.5, 0.5) * SIZE
			var z := rng.randf_range(-0.5, 0.5) * SIZE
			var size := rng.randf_range(d[4], d[5])
			var yaw := rng.randf() * TAU
			# Every kind keeps to its own patches, thinning out towards their edge.
			var patch := _noise.get_noise_2d(root.position.x + x + n * 731.0, root.position.z + z - n * 377.0) * 0.5 + 0.5
			if patch < 1.0 - float(d[3]) - 0.12 + rng.randf() * 0.12:
				continue
			var y := data.height_at(root.position.x + x, root.position.z + z)
			if -y < d[0] or -y > d[1]:
				continue
			if id.begins_with("kelp"):   # Never grows out of the water.
				size = minf(size, (-y - 0.8) / (13.0 if id == "kelp_a" else 6.5))
			spots.append(Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * size), Vector3(x, y - 0.06, z)))
		if spots.is_empty():
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mesh_of(StringName(id))
		mm.instance_count = spots.size()
		for i in spots.size():
			mm.set_instance_transform(i, spots[i])
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.visibility_range_end = float(d[6]) + SIZE * 0.5
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if id in ["seagrass", "starfish", "pebbles_a", "anemone"] else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		root.add_child(mi)
	_rocks(root, rng)
	_finds(root, k, rng)
	return root


func _rocks(root: Node3D, rng: RandomNumberGenerator) -> void:
	for i in 2:
		var x := root.position.x + rng.randf_range(-0.4, 0.4) * SIZE
		var z := root.position.z + rng.randf_range(-0.4, 0.4) * SIZE
		var roll := rng.randf()
		var yaw := rng.randf() * TAU
		var size := rng.randf_range(0.6, 1.3)
		var y := data.height_at(x, z)
		if roll > 0.42 or -y < 5.0 or data.pois.any(func(p: Dictionary) -> bool: return Vector2(p.x - x, p.z - z).length() < 32.0):
			continue
		var id: StringName = &"reef"
		if roll < 0.13 and -y > 20.0:
			id = &"sea_spire"
			size = minf(size, (-y - 4.0) / 17.0)
		elif roll < 0.18 and -y > 22.0:
			id = &"sea_arch"
		ModelSpawner.spawn(root, id, Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * size), Vector3(x, y - 0.5, z) - root.position), 170.0)


func _finds(root: Node3D, k: Vector2i, rng: RandomNumberGenerator) -> void:
	var i := 0
	for id: String in FINDS:
		var f: Array = FINDS[id]
		for t in 2:
			i += 1
			var x := root.position.x + rng.randf_range(-0.5, 0.5) * SIZE
			var z := root.position.z + rng.randf_range(-0.5, 0.5) * SIZE
			var hit := rng.randf() < float(f[2])
			var n := rng.randi_range(1, 3) if id in ["kelp", "seashell"] else 1
			var key := "garden:%d,%d:%d" % [k.x, k.y, i]
			var y := data.height_at(x, z)
			if not hit or -y < f[0] or -y > f[1] or game.loot.taken.has(key):
				continue
			var p := Pickup.create(game, ItemStack.make(StringName(id), n, clampf(rng.randfn(0.55, 0.18), 0.1, 1.0)), 1.7)
			p.position = Vector3(x, y, z) - root.position
			p.rotation.y = rng.randf() * TAU
			p.taken.connect(func() -> void:
				game.loot.taken[key] = true
				game.count("gathered"))
			root.add_child(p)
