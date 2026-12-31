class_name WorkSites
extends Node3D
## The workplaces on the land: what the player can do there, goods on the racks and plants in the beds. A place appears
## when its building is finished and goes when it is taken down. Structure puts up the furniture from the same data.

const RACK: Array[Vector3] = [Vector3(-0.55, 0.45, 0.17), Vector3(-0.18, 0.45, 0.17), Vector3(0.18, 0.45, 0.17), Vector3(0.55, 0.45, 0.17), Vector3(-0.55, 0.83, -0.2), Vector3(-0.18, 0.83, -0.2), Vector3(0.18, 0.83, -0.2), Vector3(0.55, 0.83, -0.2)]
const VERBS := {mill = "Turn the hand mill", sawmill = "Work the saw", tannery = "Work the hide beam", weaver = "Weave at the loom", workshop = "Work at the bench", smithy = "Work at the anvil"}
const SEEN := 60.0

var game: Gameplay
var data: WorldData
var lab: LabBench
var quern: Node3D
var saw: Node3D
var choice := {}                   ## Farm id -> crop the player sows next.
var _roots: Dictionary[String, Node3D] = {}   ## Works id -> everything that belongs to it.
var _goods := {}
var _plants := {}                  ## "farm:i" -> [key, node]
var _dirty := {}
var _timer := 0.0


func setup(g: Gameplay) -> void:
	game = g
	data = g.world.data


## The building of a workplace is there: make everything in it work.
func attach(id: String) -> void:
	detach(id)
	var root := Node3D.new()
	add_child(root)
	_roots[id] = root
	_build(game.production.works[id])
	match id:
		"mill":
			quern = _tool(&"quern", id, Vector3(1.15, 1.08, 1.0))
			Shop._solid(Shop._body_on(quern), Vector3(0.7, 0.75, 0.7), Transform3D(Basis.IDENTITY, Vector3(0, 0.37, 0)))
		"sawmill":
			saw = _tool(&"saw_blade", id, Vector3(0.6, 0.42, -0.1))
		"alchemy":
			lab = LabBench.new()
			root.add_child(lab)
			lab.global_transform = frame("apothecary")
			lab.setup(game)


func detach(id: String) -> void:
	if not _roots.has(id):
		return
	_roots[id].queue_free()
	_roots.erase(id)
	_goods.erase(id)
	for k: String in _plants.keys():
		if k.begins_with(id + ":"):
			_plants.erase(k)
	match id:
		"mill": quern = null
		"sawmill": saw = null
		"alchemy": lab = null


## No rain falls inside the greenhouse.
func under_glass(p: Vector3) -> bool:
	return _roots.has("greenhouse") and AABB(Vector3(-2.7, 0.0, -4.3), Vector3(5.4, 4.0, 8.6)).has_point(frame("greenhouse").affine_inverse() * p)


# ---------------------------------------------------------------- geometry

## Position and turn of a building in the world. `place` is the model named in works.json, "shop" or "kitchen".
func frame(place: String) -> Transform3D:
	match place:
		"shop": return game.shop.global_transform
		"bench": return game.shop.bench_node.global_transform if is_instance_valid(game.shop.bench_node) else game.shop.global_transform
		"kitchen": return game.shop.kitchen.global_transform
	for id: String in game.production.works:
		if game.production.works[id].def.place == place:
			var s := game.property.of_works(id)
			if s:
				return s.global_transform
	return game.shop.global_transform


func yaw_of(place: String) -> float:
	return frame(place).basis.get_euler().y


## A point of a building in the world. Height 0 means on the ground there.
func point(place: String, local: Vector3) -> Vector3:
	var p := frame(place) * local
	if local.y == 0.0 or place == "field":
		p.y = data.height_at(p.x, p.z) + (local.y if place == "field" else 0.0)
	return p


static func _vec(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])


## Where to stand to reach the supplies or the rack of a workplace.
func beside(id: String, part: String) -> Vector3:
	var d := game.production.works[id].def
	var a: Array = d[part]
	var out := Vector3(sin(a[3]), 0, cos(a[3])) * 0.95
	return point(d.place, _vec(a) + out)


## Turn towards a store of Haulage when standing at `from`.
func face_store(key: String, from: Vector3) -> float:
	var rack := game.shop.furnishing.first("rack")
	var to := game.shop.to_global(Vector3(rack.x, 0, rack.z) if key == "storage" else game.shop.crate_place())
	if key == "yard":
		to = HomeYard.to_world(data, Property.PILE)
	if key.contains(":"):
		var d := game.production.works[key.get_slice(":", 1)].def
		to = point(d.place, _vec(d["input" if key.begins_with("in:") else "output"]))
	return atan2(to.x - from.x, to.z - from.z)


func shop_point(what: String, n := 0) -> Vector3:
	var f := ShopLayout.F
	var small := game.shop.layout.tier == 0
	var l := game.shop.layout.stand_of(game.shop.furnishing.first("rack"))
	match what:
		"till": l = game.shop.layout.behind(game.shop.furnishing.first("counter"))
		"crate": l = game.shop.crate_place() + Vector3(1.0 if not small else -0.1, 0, 0.15 if not small else 0.95)
		"porch": l = Vector3((-4.6 if not small else -5.2) + (n % 4) * 0.95, 0, 7.6 + (n % 2) * 0.7)
	var p := game.shop.to_global(l)
	if what == "porch" or (small and what == "crate"):
		p.y = data.height_at(p.x, p.z)
	return p


func shop_yaw(turn: float) -> float:
	return game.shop.global_rotation.y + turn


## On the road at the edge of the valley floor, east or west.
func gate(n: int) -> Vector3:
	var x := 78.0 if n % 2 == 0 else -78.0
	var z := HomeGenerator.road_z(x, data.world_seed)
	return Vector3(x, data.height_at(x, z), z)


# ---------------------------------------------------------------- building

func _tool(id: StringName, works: String, at: Vector3) -> Node3D:
	var n := LabBench.model(id)
	n.transform = frame(game.production.works[works].def.place) * Transform3D(Basis.IDENTITY, at)
	_roots[works].add_child(n)
	return n


func _spot(p: Workplace, at: Array, size: Vector3, what: Callable, does: Callable) -> Hotspot:
	var h := Hotspot.make(_roots[p.id], size, Vector3(0, size.y * 0.5, 0), what, does)
	h.global_transform = Transform3D(Basis(Vector3.UP, yaw_of(p.def.place) + at[3]), point(p.def.place, _vec(at)))
	return h


func _build(p: Workplace) -> void:
	if not p.def.has("board"):
		return
	_spot(p, p.def.board, Vector3(1.2, 2.0, 0.35), func() -> String: return "%s: orders and people" % p.def.title, func() -> void: game.ui.open_works(p.id))
	for part: Array in [["input", p.input, "Supplies"], ["output", p.output, "Finished goods"]]:
		var inv: Inventory = part[1]
		_spot(p, p.def[part[0]], Vector3(0.95, 0.9, 0.85) if part[0] == "input" else Vector3(1.6, 1.15, 0.9), func() -> String: return "%s   %d / %d l" % [part[2], ceili(inv.bulk()), inv.max_bulk] if p.owned else "", func() -> void: game.ui.open_transfer(inv))
	if not p.has_meta("watched"):
		p.set_meta("watched", true)
		p.output.changed.connect(func() -> void: _dirty[p.id] = true)
	_dirty[p.id] = true
	if p.def.has("work_at"):
		var a: Array = p.def.work_at
		_spot(p, [a[0], maxf(a[1] - 0.25, 0.1), a[2], 0.0], Vector3(1.15, 0.8, 1.0), func() -> String: return VERBS[p.id] if p.owned else "", func() -> void: game.ui.open_craft(p.id))
	for i in p.beds.size():
		var b: Array = p.def.beds[i]
		var h := _spot(p, b, Vector3(3.0, 0.7, 1.1), _bed_prompt.bind(p, i), _bed_action.bind(p, i))
		h.hold = 0.8
		h.alt_prompt = func() -> String: return "Another crop" if p.owned and i < p.open_beds() and p.beds[i].crop == &"" else ""
		h.alt_action = _next_crop.bind(p)


# ---------------------------------------------------------------- beds by hand

func crop_of(p: Workplace) -> CraftDef:
	var list := p.available()
	for c in list:
		if c.id == choice.get(p.id, &""):
			return c
	for c in list:   # Something there is seed for.
		if game.pack.count(c.id) + p.input.count(c.id) > 0:
			return c
	return list[0]


func _next_crop(p: Workplace) -> void:
	var list := p.available()
	choice[p.id] = list[(list.find(crop_of(p)) + 1) % list.size()].id


func _bed_prompt(p: Workplace, i: int) -> String:
	if not p.owned:
		return ""
	if i >= p.open_beds():
		return "Overgrown. Improve the %s to use this bed" % ("field" if p.id == "field" else "greenhouse")
	var b := p.beds[i]
	if b.crop == &"":
		var c := crop_of(p)
		return "Sow %s   %d in reach" % [c.title().to_lower(), game.pack.count(c.id) + p.input.count(c.id)]
	var title := Items.of(b.crop).title.to_lower()
	if b.is_ripe():
		return "Harvest %s" % title
	return "Water the %s   %d%% grown" % [title, int(b.t * 100.0)] if b.water < 0.7 else "%s   %d%% grown, soil is wet" % [Items.of(b.crop).title, int(b.t * 100.0)]


func _bed_action(p: Workplace, i: int) -> void:
	if not p.owned or i >= p.open_beds():
		return
	var b := p.beds[i]
	var h := point(p.def.place, _vec(p.def.beds[i]))
	if b.crop == &"":
		var c := crop_of(p)
		for inv: Inventory in [game.pack, p.input]:
			for s in inv.stacks:
				if s.id == c.id and s.prep == &"":
					b.sow(c.id, inv.take(s, 1).quality)
					game.world.player.play_action("pickup")
					game.sound(&"place", h)
					return
		game.world.hud.toast("You need one %s as seed." % c.title().to_lower())
	elif b.is_ripe():
		var craft := WorksData.craft(p.id, b.crop)
		var s := b.harvest(craft, 1 if p.level >= 3 else 0, 0.8)
		p.made += s.count
		game.world.player.play_action("pickup")
		game.sound(&"pickup", h)
		game.ui.notice("%s x%d" % [s.title(), s.count], s.id)
		game.pack.add(s)
		if s.count > 0:
			p.output.add(s)
		if s.count > 0:
			game.drop_stack(s, game.world.player.global_position)
	elif b.water < 0.7:
		b.water = 1.0
		game.world.player.play_action("reach")
		game.sound(&"splash", h)


# ---------------------------------------------------------------- what can be seen

func _process(delta: float) -> void:
	_timer -= delta
	if game == null or not game.world.ready_to_play or _timer > 0.0:
		return
	_timer = 0.25
	var eye := game.world.player.global_position
	for t: Array in [[lab, 45.0], [quern, 40.0], [saw, 70.0]]:
		if t[0]:
			t[0].visible = eye.distance_to(t[0].global_position) < t[1]
	for id: String in _roots:
		var p := game.production.works[id]
		if _dirty.has(p.id) and point(p.def.place, Vector3.ZERO).distance_to(eye) < SEEN + 30.0:
			_dirty.erase(p.id)
			_show_goods(p)
		for i in p.beds.size():
			_show_bed(p, i, eye)


func _show_goods(p: Workplace) -> void:
	if _goods.has(p.id):
		_goods[p.id].queue_free()
	var root := Node3D.new()
	_roots[p.id].add_child(root)
	_goods[p.id] = root
	var a: Array = p.def.output
	root.global_transform = Transform3D(Basis(Vector3.UP, yaw_of(p.def.place) + a[3]), point(p.def.place, _vec(a)))
	var spot := 0
	for s in p.output.stacks:
		var box := ShelfFixture.size_of(s.id)
		var fit := minf(1.0, minf(0.36 / maxf(minf(box.x, box.z), 0.01), 0.34 / maxf(box.y, 0.01)))
		var turned := box.x > box.z * 1.3 and box.x * fit > 0.38   # Long things lie with their end to the front.
		for k in mini(ceili(s.count / 4.0), 3):
			if spot >= RACK.size():
				return
			for layer in clampi(int(0.3 / maxf(box.y * fit, 0.02)), 1, mini(s.count, 4)):
				var m := Items.model(s.id)
				m.scale = Vector3.ONE * fit * minf(1.0, 0.62 / maxf(maxf(box.x, box.z) * fit, 0.01))
				m.position = RACK[spot] + Vector3(0, layer * box.y * m.scale.y, 0)
				m.rotation.y = (PI * 0.5 if turned else 0.0) + 0.1 * (spot % 3 - 1)
				root.add_child(m)
				for mi: MeshInstance3D in m.find_children("*", "MeshInstance3D", true, false):
					mi.visibility_range_end = SEEN * 0.6
			spot += 1


func _show_bed(p: Workplace, i: int, eye: Vector3) -> void:
	var id := "%s:%d" % [p.id, i]
	var b := p.beds[i]
	var old: Array = _plants.get(id, ["", null])
	var key := "" if b.crop == &"" else "%s %d %s" % [b.crop, int(b.t * 6.0), b.is_dry()]
	if key == old[0]:
		return
	var at := point(p.def.place, _vec(p.def.beds[i]))
	if at.distance_to(eye) > 130.0:
		return
	if old[1]:
		old[1].queue_free()
	var root: Node3D = null
	if key != "":
		root = Node3D.new()
		_roots[p.id].add_child(root)
		root.global_transform = Transform3D(Basis(Vector3.UP, yaw_of(p.def.place) + p.def.beds[i][3]), at)
		var size := lerpf(0.22, 1.0, float(int(b.t * 6.0)) / 6.0)
		var c := WorksData.craft(p.id, b.crop)
		if c.model != &"":
			var m := LabBench.model(c.model)
			m.scale = Vector3(1.0 if c.model != &"crop_cabbage" else 0.9, size, 1.0)
			root.add_child(m)
		else:
			var box := ShelfFixture.size_of(b.crop)
			var big := clampf(0.34 / maxf(maxf(box.x, box.y), 0.05), 0.8, 3.0) * size
			for k in 14:   # Herbs stand in two rows.
				var m := Items.model(b.crop)
				m.scale = Vector3.ONE * big
				m.position = Vector3(-1.25 + (k / 2) * 0.42, 0.12, -0.22 if k % 2 == 0 else 0.22)
				m.rotation = Vector3(-0.9 if box.y < box.z * 0.6 else 0.0, k * 2.4, 0)
				root.add_child(m)
		for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
			mi.visibility_range_end = 110.0
	_plants[id] = [key, root]
