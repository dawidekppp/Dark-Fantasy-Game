class_name SeaPlaces
extends RefCounted
## What lies on the sea floor: sunken ships, drowned ruins, caves with air, pearl beds, ore, vents, treasure.
## They are ordinary places of the map (data.pois), so the chart, the journal, contracts and saves know them.

## type: names, [shallowest, deepest], how many at the coast / in the open deep / elsewhere, least normal.y
const KINDS := {
	sunken_ship = [["The Patient Widow", "Gannet's Rest", "The Black Tithe", "Mercy of Orren", "The Last Toll", "Queen Under", "The Salt Bride"], [12.0, 36.0], 2, 4, 1, 0.93],
	drowned_ruin = [["The Bell Street", "Lower Hallow", "The Kneeling Kings", "House of Tides", "The Wet Court"], [8.0, 24.0], 2, 2, 1, 0.93],
	sea_grotto = [["The Held Breath", "Drowned Lung", "The Quiet Room", "Seal's Chapel"], [20.0, 44.0], 1, 2, 0, 0.92],
	pearl_bed = [["Pearl bed", "The White Table", "Oyster ground"], [6.0, 22.0], 2, 3, 1, 0.92],
	sea_vein = [["Drowned vein", "The Green Seam", "Ore reef"], [12.0, 46.0], 2, 3, 1, 0.86],
	sea_gate = [["The Tide Gate", "The Arch of Teeth", "Door to Nowhere"], [18.0, 48.0], 1, 2, 1, 0.90],
	vent_field = [["The Smoking Floor", "The Kettles", "Hell's Chimneys"], [30.0, 56.0], 1, 2, 0, 0.90],
	whale_fall = [["The Old Whale", "The Long Ribs"], [26.0, 54.0], 1, 1, 0, 0.90],
}
## type: [distance of the loose finds, how many, crates, common, rare]. Same tables as Loot.PLACES.
const LOOT := {
	sunken_ship = [[4.0, 15.0], 5, 3, {old_coin = 5, rope = 1, amphora = 2, silver_ring = 2, driftwood = 1, bone = 2, pepper = 1}, {strongbox = 2, brass_astrolabe = 2.5, black_pearl = 1.2, marble_bust = 1, idol = 1, old_kings_crown = 0.15}],
	drowned_ruin = [[3.0, 14.0], 6, 1, {old_coin = 4, amphora = 3, silver_ring = 1.5, red_coral = 2}, {idol = 3, rune_tablet = 2, statue = 1, funeral_mask = 1.5, marble_bust = 1}],
	sea_grotto = [[3.0, 6.0], 3, 0, {pearl = 2, amphora = 2, red_coral = 2, old_coin = 3}, {black_pearl = 2, brass_astrolabe = 1.5, idol = 1}],
	sea_gate = [[2.0, 7.0], 2, 0, {red_coral = 3, sea_sponge = 2, pearl = 1}, {black_pearl = 1}],
	whale_fall = [[3.0, 12.0], 5, 0, {bone = 4, shark_tooth = 3, whale_oil = 1.5}, {ambergris = 3, black_pearl = 0.6}],
	vent_field = [[3.0, 13.0], 7, 0, {brimglass = 6, sulphur = 3, copper_ore = 1}, {brimglass = 4, bloodstone = 1, silver_ore = 2}],
}
const VEINS: Array[StringName] = [&"silver_ore", &"copper_ore", &"iron_ore", &"silver_ore", &"quartz"]


static func has(type: String) -> bool:
	return KINDS.has(type)


## Fills the sea of an expedition land. Runs after the places on land have been chosen.
static func place(w: WorldData, to: Dictionary) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([w.world_seed, "sea places"])
	var col := 2 if to.kind == "coast" else (3 if to.kind == "deep" else 4)
	for type: String in KINDS:
		var k: Array = KINDS[type]
		var want: int = k[col] + (1 if int(to.tier) == 3 and k[col] > 0 else 0)
		if want == 0:
			continue
		var names: Array = k[0].duplicate()
		var n := 0
		for s in SeaFloor.spots(w, type, want * 3, k[1][0], k[1][1], 130.0, k[5]):
			if n >= want:
				break
			if w.pois.any(func(q: Dictionary) -> bool: return Vector2(q.x - s.x, q.z - s.z).length() < 95.0):
				continue
			var fall := w.normal_at(s.x, s.z, 12.0)
			var pick := rng.randi() % names.size()
			w.pois.append({id = "sea_%s_%d" % [type, n], type = type, name = names[pick], x = s.x, z = s.z, rot = atan2(fall.x, fall.z) + (PI * 0.5 if type == "sunken_ship" else 0.0), sea = true})
			if names.size() > 1:
				names.remove_at(pick)
			n += 1


# ---------------------------------------------------------------- what stands there

static func build(b: PlaceBuilder, type: String) -> void:
	var r := b.rng
	match type:
		"sunken_ship":
			b.put(&"sunken_ship", 0, 0, 0.0, {sink = 0.5, reach = 240.0})
			b.put(&"anchor", 7.5, 13.0, r.randf() * TAU, {tilt = Basis(Vector3.RIGHT, 0.35), sink = 0.4})
			_ring(b, [&"barrel_a", &"crate_b", &"barrel_a"], 6, 6.0, 15.0, 0.3)
			_ring(b, [&"sponge", &"anemone", &"coral_fan"], 12, 4.0, 14.0, 0.1)
		"drowned_ruin":
			for i in 5:
				b.put(&"column_a" if i % 2 else &"column_broken", -5.0 + i * 2.5, -5.0, r.randf() * TAU, {sink = 0.4, tilt = Basis(Vector3.RIGHT, r.randf_range(-0.12, 0.12))})
				b.put(&"column_broken", -5.0 + i * 2.5, 5.0, r.randf() * TAU, {sink = 0.5 + r.randf() * 0.8, tilt = Basis(Vector3.FORWARD, r.randf_range(-0.2, 0.2))})
			b.put(&"statue_a", 0, -8.5, 0.0, {size = 1.5, sink = 0.3})
			b.put(&"statue_broken", 8.5, 1.0, -PI * 0.5, {sink = 0.4, tilt = Basis(Vector3.RIGHT, 0.3)})
			b.put(&"altar", 0, -1.0, 0.0, {sink = 0.15})
			_ring(b, [&"wall_broken", &"slabs_a", &"column_broken"], 7, 8.0, 15.0, 0.4)
			_ring(b, [&"sponge", &"anemone", &"coral_horn", &"starfish"], 14, 2.0, 13.0, 0.05)
		"sea_grotto":
			b.put(&"grotto", 0, 0, 0.0, {sink = 0.4, reach = 240.0})
			b.after(func() -> void: _air(b))
			_ring(b, [&"coral_fan", &"sponge", &"anemone"], 10, 14.0, 20.0, 0.1)
		"pearl_bed":
			_ring(b, [&"reef"], 2, 9.0, 13.0, 0.8)
			_ring(b, [&"sponge", &"coral_horn", &"anemone", &"starfish"], 16, 2.0, 10.0, 0.05)
		"sea_vein":
			b.put(&"reef", 0, 0, r.randf() * TAU, {size = 0.8, sink = 0.5})
			_ring(b, [&"crag_b", &"rock_a"], 5, 6.0, 11.0, 0.5)
		"sea_gate":
			b.put(&"sea_arch", 0, 0, 0.0, {sink = 0.6, reach = 240.0})
			_ring(b, [&"coral_fan", &"sponge"], 12, 4.0, 13.0, 0.1)
		"vent_field":
			for i in 5:
				var a := i * TAU / 5.0 + r.randf() * 0.6
				var d := r.randf_range(3.0, 9.0)
				var size := r.randf_range(0.6, 1.4)
				b.put(&"smoker", cos(a) * d, sin(a) * d, r.randf() * TAU, {size = size, sink = 0.3})
				b.after(func() -> void: _smoke(b, b.ground(cos(a) * d, sin(a) * d) + Vector3(0, 5.2 * size, 0), size))
		"whale_fall":
			b.put(&"giant_ribs", 0, 0, 0.0, {sink = 0.5})
			_ring(b, [&"bones_a", &"bones_human", &"sponge"], 6, 4.0, 12.0, 0.1)


static func _ring(b: PlaceBuilder, ids: Array, n: int, r0: float, r1: float, sink: float) -> void:
	for i in n:
		var a := b.rng.randf() * TAU
		var d := b.rng.randf_range(r0, r1)
		b.put(ids[b.rng.randi() % ids.size()], cos(a) * d, sin(a) * d, b.rng.randf() * TAU, {sink = sink, size = b.rng.randf_range(0.8, 1.35)})


## The dry half of the cave: air above 4.2 m, a dim light, the water's own surface.
static func _air(b: PlaceBuilder) -> void:
	var at := b.ground(0, 0) - Vector3(0, 0.4, 0)
	var holder := Node3D.new()
	b.root.add_child(holder)
	holder.global_position = at
	var id := holder.get_instance_id()
	SeaAir.add(id, at, 9.6, at.y + 4.2)
	holder.tree_exiting.connect(SeaAir.remove.bind(id))
	var disc := MeshInstance3D.new()
	var m := PlaneMesh.new()
	m.size = Vector2(18, 18)
	m.subdivide_width = 4
	m.subdivide_depth = 4
	disc.mesh = m
	disc.position.y = 4.2
	disc.material_override = MaterialLibrary.get_material("water_pool")
	holder.add_child(disc)
	var room := RoomVolume.new()
	room.kind = &"cave"
	room.size = Vector3(19, 11, 19)
	room.position.y = 4.5
	holder.add_child(room)
	for i in 5:   # Glowing fungus is all the light there is.
		var a := i * 1.1 + 0.6
		var cap := ModelSpawner.spawn(holder, &"mushroom_glow", Transform3D(Basis(Vector3.UP, a).scaled(Vector3.ONE * 1.6), Vector3(cos(a) * 4.2, 4.5, -3.4 - 2.0 * sin(a))), 60.0)
		cap.name = "glow%d" % i
	var l := OmniLight3D.new()
	l.light_color = Color(0.35, 0.85, 0.8)
	l.light_energy = 3.2
	l.omni_range = 16.0
	l.position = Vector3(0, 6.6, -3.5)
	holder.add_child(l)


static func _smoke(b: PlaceBuilder, at: Vector3, size: float) -> void:
	var p := GPUParticles3D.new()
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	m.emission_sphere_radius = 0.15
	m.direction = Vector3.UP
	m.spread = 9.0
	m.initial_velocity_min = 0.7
	m.initial_velocity_max = 1.4
	m.gravity = Vector3(0.04, 0.02, 0.02)
	m.scale_min = 0.6
	m.scale_max = 1.5
	var grow := Curve.new()
	grow.add_point(Vector2(0, 0.25))
	grow.add_point(Vector2(1, 1))
	var ct := CurveTexture.new()
	ct.curve = grow
	m.scale_curve = ct
	p.process_material = m
	var q := QuadMesh.new()
	q.size = Vector2(1.7, 1.7) * size
	var s := StandardMaterial3D.new()
	s.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	s.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	s.albedo_texture = Effects.soft_dot()
	s.albedo_color = Color(0.012, 0.012, 0.015, 0.4)
	s.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	q.material = s
	p.draw_pass_1 = q
	p.amount = 26
	p.lifetime = 6.0
	p.preprocess = 6.0
	p.visibility_range_end = 90.0
	p.visibility_aabb = AABB(Vector3(-3, -1, -3), Vector3(6, 12, 6))
	b.root.add_child(p)
	p.global_position = at
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.35, 0.1)
	l.light_energy = 2.2
	l.omni_range = 5.5
	l.distance_fade_enabled = true
	l.distance_fade_begin = 50.0
	b.root.add_child(l)
	l.global_position = at - Vector3(0, 0.3, 0)


# ---------------------------------------------------------------- what can be taken

static func fill(l: Loot, root: Node3D, p: Dictionary, rng: RandomNumberGenerator) -> void:
	var d := l.data
	var spot := func(x: float, z: float) -> Vector3:
		var q := Vector2(p.x, p.z) + Vector2(x, z).rotated(-p.rot)
		return Vector3(q.x, d.height_at(q.x, q.y), q.y)
	if p.type == "pearl_bed":
		for i in 7:
			var a := i * TAU / 7.0 + rng.randf_range(-0.3, 0.3)
			var r := rng.randf_range(2.0, 7.5)
			_clam(l, root, "%s:%d" % [p.id, i], spot.call(cos(a) * r, sin(a) * r), rng)
		return
	if p.type == "sea_vein":
		var id := VEINS[rng.randi() % VEINS.size()]
		for i in 7:
			var a := i * TAU / 7.0
			var key := "%s:%d" % [p.id, i]
			var s := ItemStack.make(id, rng.randi_range(1, 3), clampf(rng.randfn(0.62 + l.luck, 0.14), 0.15, 1.0))
			if not l.taken.has(key):
				var ore := l._lay(root, key, s, spot.call(cos(a) * 6.8, sin(a) * 5.6), a)
				ore.hold = Loot.ORE_HOLD
				ore.scale = Vector3.ONE * 1.7
		return
	var t: Array = LOOT[p.type]
	var table := [0, 0, t[3], t[4]]
	for i in int(t[1]) + int(t[2]):
		var a := rng.randf() * TAU
		var r := rng.randf_range(t[0][0], t[0][1])
		var pos: Vector3 = spot.call(cos(a) * r, sin(a) * r)
		var key := "%s:%d" % [p.id, i]
		if i >= int(t[1]):
			l._crate(root, key, pos, a, _goods(l, table, rng, 0.3))
			continue
		var s := l._roll(table, rng, 0.25)
		if p.type == "sea_grotto":   # On the dry ledge.
			var q := Vector2(p.x, p.z) + Vector2(rng.randf_range(-3.5, 3.5), rng.randf_range(-6.2, -4.0)).rotated(-p.rot)
			pos = Vector3(q.x, d.height_at(p.x, p.z) + 4.22, q.y)
		if not l.taken.has(key):
			l._lay(root, key, s, pos, rng.randf() * TAU)
	var chest := Vector3.INF
	match p.type:
		"sunken_ship": chest = Vector3(-0.7, 3.65, -12.0)    # The captain's cabin.
		"sea_grotto": chest = Vector3(0.0, 4.2, -5.6)
		"sea_gate": chest = Vector3(0.0, 0.0, 0.5)
		"drowned_ruin": chest = Vector3(0.0, 0.0, -6.6)
	if chest != Vector3.INF:
		var q := Vector2(p.x, p.z) + Vector2(chest.x, chest.z).rotated(-p.rot)
		var y := d.height_at(p.x, p.z) + chest.y if chest.y > 0.0 else d.height_at(q.x, q.y)
		l._crate(root, "%s:chest" % p.id, Vector3(q.x, y, q.y), p.rot, _goods(l, table, rng, 0.75))


static func _goods(l: Loot, table: Array, rng: RandomNumberGenerator, rare: float) -> Array[ItemStack]:
	var out: Array[ItemStack] = []
	for k in rng.randi_range(2, 4):
		out.append(l._roll(table, rng, rare))
	return out


static func _clam(l: Loot, root: Node3D, key: String, at: Vector3, rng: RandomNumberGenerator) -> void:
	var size := rng.randf_range(0.55, 1.1)
	var c := ModelSpawner.spawn(root, &"clam", Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * size), at - Vector3(0, 0.12, 0)), 90.0)
	var black := rng.randf() < 0.12 + l.luck
	var empty := rng.randf() < 0.25
	if l.taken.has(key) or empty:
		return
	var pearl := MeshInstance3D.new()
	var m := SphereMesh.new()
	m.radius = 0.075
	m.height = 0.15
	pearl.mesh = m
	pearl.material_override = MaterialLibrary.get_material("c_17171f_12_m" if black else "c_e9e2d6_14")
	pearl.position = Vector3(0, 0.42, 0)
	c.add_child(pearl)
	var h := Hotspot.make(c, Vector3(1.7, 1.1, 1.5), Vector3(0, 0.45, 0), func() -> String: return "Reach into the clam", Callable(), c)
	h.hold = 1.1
	h.action = func() -> void:
		l.taken[key] = true
		pearl.queue_free()
		h.queue_free()
		l.game.count("gathered")
		l.game.collect(ItemStack.make(&"black_pearl" if black else &"pearl", 1, clampf(rng.randfn(0.6, 0.2), 0.1, 1.0)))
		if rng.randf() < 0.2:   # It closes on slow fingers.
			l.game.world.player.hurt(9.0, "Held under by a clam")
			l.game.world.hud.toast("The shell snaps shut on your hand.")
