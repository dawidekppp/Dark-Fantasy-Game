class_name WorkSites
extends Node3D
## The workplaces in the village: where everything stands, what the player can do there, goods on the racks and
## plants in the beds. The furniture itself is placed by SettlementBuilder from the same data.

const RACK: Array[Vector3] = [Vector3(-0.55, 0.45, 0.17), Vector3(-0.18, 0.45, 0.17), Vector3(0.18, 0.45, 0.17), Vector3(0.55, 0.45, 0.17), Vector3(-0.55, 0.83, -0.2), Vector3(-0.18, 0.83, -0.2), Vector3(0.18, 0.83, -0.2), Vector3(0.55, 0.83, -0.2)]
const VERBS := {mill = "Turn the hand mill", sawmill = "Work the saw", tannery = "Work the hide beam", weaver = "Weave at the loom", workshop = "Work at the bench", smithy = "Work at the anvil"}
const SEEN := 60.0

var game: Gameplay
var data: WorldData
var lab: LabBench
var quern: Node3D
var saw: Node3D
var choice := {}                   ## Farm id -> crop the player sows next.
var _goods := {}
var _plants := {}                  ## "farm:i" -> [key, node]
var _dirty := {}
var _timer := 0.0


func setup(g: Gameplay) -> void:
	game = g
	data = g.world.data
	for p: Workplace in g.production.works.values():
		_build(p)
	quern = _tool(&"quern", "granary", Vector3(1.15, 1.08, 1.0))
	Shop._solid(Shop._body_on(quern), Vector3(0.7, 0.75, 0.7), Transform3D(Basis.IDENTITY, Vector3(0, 0.37, 0)))
	saw = _tool(&"saw_blade", "sawmill", Vector3(0.6, 0.42, -0.1))
	lab = LabBench.new()
	add_child(lab)
	lab.global_transform = frame("apothecary")
	lab.setup(g)


## No rain falls inside the greenhouse.
func under_glass(p: Vector3) -> bool:
	return AABB(Vector3(-2.7, 0.0, -4.3), Vector3(5.4, 4.0, 8.6)).has_point(frame("greenhouse").affine_inverse() * p)


# ---------------------------------------------------------------- geometry

## Position and turn of a building in the world.
func frame(place: String) -> Transform3D:
	if place == "shop":
		return game.shop.global_transform
	var o := SettlementBuilder.origin_of(place)
	var v := Vector2(o.x, o.y).rotated(-data.settlement_rot)
	var x := data.settlement.x + v.x
	var z := data.settlement.z + v.y
	return Transform3D(Basis(Vector3.UP, data.settlement_rot + o.z), Vector3(x, data.height_at(x, z), z))


func yaw_of(place: String) -> float:
	return game.shop.global_rotation.y if place == "shop" else data.settlement_rot + SettlementBuilder.origin_of(place).z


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
	var to := game.shop.to_global(Vector3(4.8, 0, -4.2) if key == "storage" else Vector3(-3.9, 0, 4.85))
	if key.contains(":"):
		var d := game.production.works[key.get_slice(":", 1)].def
		to = point(d.place, _vec(d["input" if key.begins_with("in:") else "output"]))
	return atan2(to.x - from.x, to.z - from.z)


func shop_point(what: String, n := 0) -> Vector3:
	var f := ShopLayout.F
	var l := Vector3(3.85, f, -3.7)
	match what:
		"till": l = Vector3(3.3, f, -0.5)
		"crate": l = Vector3(-2.75, f, 5.0)
		"porch": l = Vector3(-4.6 + (n % 4) * 0.95, 0, 7.6 + (n % 2) * 0.7)
	var p := game.shop.to_global(l)
	if what == "porch":
		p.y = data.height_at(p.x, p.z)
	return p


func shop_yaw(turn: float) -> float:
	return game.shop.global_rotation.y + turn


## On the road outside one of the gates.
func gate(n: int) -> Vector3:
	var a: float = RoadNetwork.GATES[n % RoadNetwork.GATES.size()]
	var r := RoadNetwork.GATE_RADIUS + 20.0
	return point("field", Vector3(cos(a) * r, 0, sin(a) * r))


# ---------------------------------------------------------------- building

func _tool(id: StringName, place: String, at: Vector3, yaw := 0.0) -> Node3D:
	var n := LabBench.model(id)
	n.transform = frame(place) * Transform3D(Basis(Vector3.UP, yaw), at)
	add_child(n)
	return n


func _spot(p: Workplace, at: Array, size: Vector3, what: Callable, does: Callable) -> Hotspot:
	var h := Hotspot.make(self, size, Vector3(0, size.y * 0.5, 0), what, does)
	h.global_transform = Transform3D(Basis(Vector3.UP, yaw_of(p.def.place) + at[3]), point(p.def.place, _vec(at)))
	return h


func _build(p: Workplace) -> void:
	if not p.def.has("board"):
		return
	_spot(p, p.def.board, Vector3(1.2, 2.0, 0.35), func() -> String: return "%s: orders and people" % p.def.title if p.owned else "%s   for lease, %d coins" % [p.def.title, int(p.def.lease)], func() -> void: game.ui.open_works(p.id))
	for part: Array in [["input", p.input, "Supplies"], ["output", p.output, "Finished goods"]]:
		var inv: Inventory = part[1]
		_spot(p, p.def[part[0]], Vector3(0.95, 0.9, 0.85) if part[0] == "input" else Vector3(1.6, 1.15, 0.9), func() -> String: return "%s   %d / %d l" % [part[2], ceili(inv.bulk()), inv.max_bulk] if p.owned else "", func() -> void: game.ui.open_transfer(inv))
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
	lab.visible = eye.distance_to(lab.global_position) < 45.0
	quern.visible = eye.distance_to(quern.global_position) < 40.0
	saw.visible = eye.distance_to(saw.global_position) < 70.0
	for p: Workplace in game.production.works.values():
		if _dirty.has(p.id) and point(p.def.place, Vector3.ZERO).distance_to(eye) < SEEN + 30.0:
			_dirty.erase(p.id)
			_show_goods(p)
		for i in p.beds.size():
			_show_bed(p, i, eye)


func _show_goods(p: Workplace) -> void:
	if _goods.has(p.id):
		_goods[p.id].queue_free()
	var root := Node3D.new()
	add_child(root)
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
		add_child(root)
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
