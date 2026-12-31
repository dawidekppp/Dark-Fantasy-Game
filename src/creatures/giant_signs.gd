class_name GiantSigns
extends Node3D
## What a giant leaves on its round: broken and trampled trees, footprints, shed goods, burned rings, the remains of a meal.
## Someone who reads the ground knows what lives here long before it comes into view.

const PRINTS := 44                  ## Decals in use at once, the nearest ones.
const PRINT_RANGE := 95.0
const TREE_RANGE := 230.0
const LIVE := 90                    ## Fresh prints that are remembered.

var giants: Giants
var world: World
var trees: Array = []               ## [x, z, yaw, size, kind]: kind 0 whole trunk down, 1 stump with its crown beside it.
var goods: Array = []               ## [x, z, item, taken]
var sites: Array = []               ## [x, z, yaw, kind]: rings and kill sites.
var _prints: Array[Array] = []      ## Old prints: [Vector3, yaw, size, kind]. Derived from the round.
var _fresh: Array[Array] = []
var _scars: Array[Array] = []
var _decals: Array[Decal] = []
var _nodes := {}                    ## key -> Node3D that stands now.
var _timer := 0.0
var _felled := 0.0


func setup(g: Giants) -> void:
	giants = g
	world = g.world


## Before the forest grows: breaks the trees along one round. Done once per expedition.
func prepare(plan: Dictionary) -> void:
	var info: Dictionary = Giants.all().kinds[plan.id]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([world.data.world_seed, plan.id, "signs"])
	var width := Species.of(StringName(plan.id)).radius * 1.25
	var bends := int(info.bends)
	var route: Array = plan.route
	for i in route.size():
		var a := Vector2(route[i][0], route[i][2])
		var b := Vector2(route[(i + 1) % route.size()][0], route[(i + 1) % route.size()][2])
		var dir := (b - a).normalized()
		var n := ceili(a.distance_to(b) / 9.0)
		for k in n:
			var p := a.lerp(b, float(k) / n)
			if bends > 0:
				for t in world.gameplay.lumber.trees_near(p, width):
					world.changes.remove_slot(t.chunk, t.slot)
					if trees.size() < 70 and rng.randf() < bends / 20.0 + 0.12:   # The rest was eaten or trodden into the ground long ago.
						trees.append([snappedf(t.at.x, 0.1), snappedf(t.at.z, 0.1), snappedf(atan2(dir.x, dir.y) + rng.randf_range(-0.5, 0.5), 0.01), snappedf(t.size, 0.01), 1 if rng.randf() < 0.45 else 0])
	var walk := _length(route)
	for id: String in info.shed:
		for i in int(info.shed[id]):
			var at := _along(route, rng.randf() * walk)
			var p: Vector2 = at[0] + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(2.0, 7.0)
			if world.data.water_level_at(p.x, p.y, world.data.height_at(p.x, p.y)) <= world.data.height_at(p.x, p.y) + 0.05:
				goods.append([snappedf(p.x, 0.1), snappedf(p.y, 0.1), id, 0])
	if plan.id == "cinderwyrm":
		for i in 9:
			var at := _along(route, walk * (i + rng.randf() * 0.7) / 9.0)
			sites.append([snappedf(at[0].x, 0.1), snappedf(at[0].y, 0.1), rng.randf() * TAU, "ring"])
	elif plan.id == "rimefang":
		for i in 3:
			var at := _along(route, walk * (i + 0.5) / 3.0)
			sites.append([snappedf(at[0].x + at[1].y * 9.0, 0.1), snappedf(at[0].y - at[1].x * 9.0, 0.1), rng.randf() * TAU, "kill"])
	elif plan.id == "cragback":
		sites.append([route[0][0], route[0][2], 0.0, "bed"])


static func _length(route: Array) -> float:
	var l := 0.0
	for i in route.size():
		var q: Array = route[(i + 1) % route.size()]
		l += Vector2(route[i][0], route[i][2]).distance_to(Vector2(q[0], q[2]))
	return l


## Point and direction a number of metres along the round.
static func _along(route: Array, d: float) -> Array:
	for i in route.size():
		var a := Vector2(route[i][0], route[i][2])
		var q: Array = route[(i + 1) % route.size()]
		var b := Vector2(q[0], q[2])
		var l := a.distance_to(b)
		if d <= l:
			return [a.lerp(b, d / maxf(l, 0.1)), (b - a).normalized()]
		d -= l
	return [Vector2(route[0][0], route[0][2]), Vector2.RIGHT]


## The old trail is worked out again from the round whenever the land is opened.
func begin() -> void:
	for plan: Dictionary in giants.plans:
		var info: Dictionary = Giants.all().kinds[plan.id]
		if info.print == "":
			continue
		var rng := RandomNumberGenerator.new()
		rng.seed = hash([world.data.world_seed, plan.id, "prints"])
		var walk := _length(plan.route)
		var d := 0.0
		var side := 1.0
		var wide := Species.of(StringName(plan.id)).radius * 0.4
		while d < walk:
			var at := _along(plan.route, d)
			var dir: Vector2 = at[1]
			if rng.randf() < 0.8:
				var p: Vector2 = at[0] + Vector2(dir.y, -dir.x) * wide * side + Vector2(rng.randfn(), rng.randfn()) * 0.4
				_prints.append([Vector3(p.x, world.data.height_at(p.x, p.y), p.y), atan2(dir.x, dir.y) + rng.randfn() * 0.1, float(info.print_size), String(info.print)])
			side = -side
			d += float(info.stride) * 0.5 * rng.randf_range(0.9, 1.1)


# ---------------------------------------------------------------- fresh marks

func step(at: Vector3, _side: float, _strength: float, g: Giant) -> void:
	if g.info.print == "" or at.distance_to(giants.eco.focus) > 260.0 or world.data.water_level_at(at.x, at.z, at.y) > at.y + 0.1:
		return
	_fresh.append([at, g.yaw, float(g.info.print_size), String(g.info.print)])
	if _fresh.size() > LIVE:
		_fresh.pop_front()
	if giants.eco.now - _felled > 0.9:
		_break_near(at, g)


## A tree under the foot does not stay standing.
func _break_near(at: Vector3, g: Giant) -> void:
	for t in world.gameplay.lumber.trees_near(Vector2(at.x, at.z), 1.6 + g.def.radius * 0.18):
		_felled = giants.eco.now
		var dir := g.forward().rotated(Vector3.UP, randf_range(-0.6, 0.6))
		var yaw := atan2(dir.x, dir.z)
		_topple(t, dir)
		world.changes.remove_slot(t.chunk, t.slot)
		world.vegetation.redo(Vector2(t.at.x, t.at.z), 1.0)
		if trees.size() < 110:
			trees.append([snappedf(t.at.x, 0.1), snappedf(t.at.z, 0.1), snappedf(yaw, 0.01), snappedf(t.size, 0.01), 0, giants.eco.now + 1.9])
		return


func _topple(t: Dictionary, dir: Vector3) -> void:
	var tree := world.vegetation.trees_model(t)
	if tree == null:
		return
	add_child(tree)
	tree.global_position = t.at
	var axis := Vector3.UP.cross(dir).normalized()
	var from := tree.quaternion
	var tw := create_tween()
	tw.tween_method(func(a: float) -> void: tree.quaternion = Quaternion(axis, a) * from, 0.0, PI * 0.48, 1.9).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(tree.queue_free)
	world.combat_view.sound("tree_break", t.at, 4.0, 1.0, 30.0)


## Where a blow landed or the wyrm came up.
func scar(at: Vector3, radius: float, g: Giant) -> void:
	_scars.append([Vector3(at.x, world.data.height_at(at.x, at.z), at.z), randf() * TAU, radius * (1.1 if g.is_worm() else 0.8), "ring" if g.is_worm() else "crater"])
	if _scars.size() > 14:
		_scars.pop_front()
	if g.is_worm() and randf() < 0.5 and g.plan.get("scales", 0) < 4:
		g.plan.scales = int(g.plan.get("scales", 0)) + 1
		var a := randf() * TAU
		goods.append([snappedf(at.x + cos(a) * 6.0, 0.1), snappedf(at.z + sin(a) * 6.0, 0.1), "wyrm_scale", 0])


# ---------------------------------------------------------------- showing what is near

func _physics_process(delta: float) -> void:
	_timer -= delta
	if world == null or _timer > 0.0 or giants.plans.is_empty():
		return
	_timer = 0.5
	var f := world.player.global_position
	_show_prints(f)
	for i in trees.size():
		var t: Array = trees[i]
		_keep("t%d" % i, Vector2(t[0] - f.x, t[1] - f.z).length() < TREE_RANGE and (t.size() < 6 or giants.eco.now > t[5]), _tree.bind(t))
	for i in goods.size():
		var s: Array = goods[i]
		_keep("g%d" % i, int(s[3]) == 0 and Vector2(s[0] - f.x, s[1] - f.z).length() < 90.0, _thing.bind(s))
	for i in sites.size():
		var s: Array = sites[i]
		_keep("s%d" % i, Vector2(s[0] - f.x, s[1] - f.z).length() < 170.0, _site.bind(s))


func _keep(key: String, wanted: bool, make: Callable) -> void:
	if wanted and not _nodes.has(key):
		_nodes[key] = make.call()
	elif not wanted and _nodes.has(key):
		if is_instance_valid(_nodes[key]):
			_nodes[key].queue_free()
		_nodes.erase(key)


func _ground(x: float, z: float) -> Vector3:
	return Vector3(x, world.data.height_at(x, z), z)


## Lies along the slope with its root plate where it stood.
func _tree(t: Array) -> Node3D:
	var n := Node3D.new()
	add_child(n)
	var at := _ground(t[0], t[1])
	var yaw := float(t[2])
	var cold := world.data.biome_at(at.x, at.z) in [5, 6]
	if int(t[4]) == 1:
		ModelSpawner.spawn(n, &"stump_b", Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3(1.0, 1.7, 1.0) * float(t[3]) * 1.3), at - Vector3(0, 0.1, 0)), TREE_RANGE)
	var dir := Vector3(sin(yaw), 0, cos(yaw))
	var far := _ground(at.x + dir.x * 6.0, at.z + dir.z * 6.0)
	var along := (far - at).normalized()
	var up := world.data.normal_at(at.x + dir.x * 3.0, at.z + dir.z * 3.0, 3.0)
	var side := up.cross(along).normalized()
	var b := Basis(side, along.cross(side).normalized(), along)
	var mid := at + along * (3.4 if int(t[4]) == 1 else 2.8)
	ModelSpawner.spawn(n, &"fallen_tree", Transform3D(b.scaled(Vector3.ONE * clampf(float(t[3]) * 1.15, 0.7, 1.5)) * Basis(Vector3.UP, PI * 0.5), mid), TREE_RANGE)
	if not cold:
		ModelSpawner.spawn(n, &"branches_a", Transform3D(Basis(Vector3.UP, yaw + 1.0).scaled(Vector3.ONE * 1.3), _ground(at.x + dir.x * 7.5, at.z + dir.z * 7.5)), 90.0)
	return n


func _thing(s: Array) -> Node3D:
	var p := Pickup.create(world.gameplay, ItemStack.make(StringName(s[2]), 1, randf_range(0.5, 0.8)), 1.0)
	add_child(p)
	p.global_position = _ground(s[0], s[1]) + Vector3(0, 0.05, 0)
	p.rotation.y = float(s[0])
	p.taken.connect(func() -> void: s[3] = 1)
	return p


func _site(s: Array) -> Node3D:
	var n := Node3D.new()
	add_child(n)
	n.global_position = _ground(s[0], s[1])
	var yaw := float(s[2])
	match String(s[3]):
		"kill":
			n.add_child(_decal(5.5, yaw, "crater"))
			for i in 4:
				var o := Vector2.from_angle(yaw + i * 1.7) * (1.2 + i * 0.8)
				ModelSpawner.spawn(n, &"bones_a", Transform3D(Basis(Vector3.UP, yaw + i).scaled(Vector3.ONE * (1.6 if i == 0 else 1.0)), _ground(s[0] + o.x, s[1] + o.y) - n.global_position), 170.0)
		"ring":
			n.add_child(_decal(7.0, yaw, "ring"))
			for i in 9:
				var o := Vector2.from_angle(yaw + i * TAU / 9.0) * (4.2 + sin(i * 2.3) * 0.7)
				ModelSpawner.spawn(n, &"boulder_a", Transform3D(Basis.from_euler(Vector3(i * 0.7, i * 1.9, 0.4)).scaled(Vector3.ONE * (0.32 + 0.2 * absf(sin(i * 1.7)))), _ground(s[0] + o.x, s[1] + o.y) - n.global_position), 170.0)
		"bed":
			n.add_child(_decal(9.0, yaw, "crater"))
	return n


func _decal(size: float, yaw: float, kind: String) -> Decal:
	var d := Decal.new()
	_dress(d, size, yaw, kind)
	return d


func _dress(d: Decal, size: float, yaw: float, kind: String) -> void:
	d.size = Vector3(size * 2.0, 3.0, size * 2.0) if kind in ["ring", "crater"] else Vector3(size, 2.4, size)
	d.rotation = Vector3(0, yaw + PI, 0)   # The toes point up in the picture, which is -Z.
	d.texture_albedo = load("res://assets/textures/print_%s.png" % kind)
	d.texture_normal = load("res://assets/textures/print_%s_n.png" % kind)
	d.normal_fade = 0.25
	d.upper_fade = 0.4
	d.lower_fade = 0.4
	d.cull_mask = 1
	d.distance_fade_enabled = true
	d.distance_fade_begin = 80.0
	d.distance_fade_length = 25.0


func _show_prints(f: Vector3) -> void:
	var near: Array = []
	for source: Array[Array] in [_scars, _fresh, _prints]:
		for p in source:
			var d := (p[0] as Vector3).distance_squared_to(f)
			if d < PRINT_RANGE * PRINT_RANGE:
				near.append([d, p])
	near.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	if not near.is_empty() and near[0][0] < 64.0:
		for g in giants.list:
			if near[0][1][3] == g.info.print or g.is_worm() and near[0][1][3] == "ring":
				giants.tell(String(g.info.track), "track:" + g.plan.id)
	for s in sites:
		if s[3] == "ring" and Vector2(s[0] - f.x, s[1] - f.z).length() < 12.0:
			giants.tell(String(Giants.all().kinds.cinderwyrm.track), "track:cinderwyrm")
	for i in mini(near.size(), PRINTS):
		if i >= _decals.size():
			var d := Decal.new()
			add_child(d)
			_decals.append(d)
		var p: Array = near[i][1]
		var d := _decals[i]
		d.visible = true
		if d.global_position != p[0]:
			_dress(d, p[2], p[1], p[3])
			d.global_position = p[0]
	for i in range(near.size(), _decals.size()):
		_decals[i].visible = false


# ---------------------------------------------------------------- saving

func to_dict() -> Dictionary:
	return {trees = trees.map(func(t: Array) -> Array: return t.slice(0, 5)), goods = goods, sites = sites}


func from_dict(d: Dictionary) -> void:
	trees = d.get("trees", trees)
	goods = d.get("goods", goods)
	sites = d.get("sites", sites)
