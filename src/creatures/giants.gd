class_name Giants
extends Node3D
## Decides whether something huge lives in this expedition, where, and what it leaves behind. The seed of the expedition
## settles it, so the same land always has the same owner. Child of Ecosystem; data/expeditions/giants.json holds the numbers.

const FILE := "res://data/expeditions/giants.json"
const CAMP := 330.0                 ## No giant lives or walks closer to the wagon.

static var _info := {}

var world: World
var eco: Ecosystem
var plans: Array = []               ## One entry per giant, saved as it is.
var list: Array[Giant] = []
var signs: GiantSigns
var told := {}                      ## Hints that were already given.
var _timer := 0.0
var _flock: Herd                    ## The deer that follow the Shepherd.


static func all() -> Dictionary:
	if _info.is_empty():
		_info = JSON.parse_string(FileAccess.get_file_as_string(FILE))
	return _info


# ---------------------------------------------------------------- choosing

func setup(w: World) -> void:
	world = w
	eco = w.creatures
	plans = choose(Session.place, w.data, String(Session.place.get("giant", "")))   # "giant" in the place forces one, for tests and pictures.
	signs = GiantSigns.new()
	add_child(signs)
	signs.setup(self)
	for p: Dictionary in plans:
		signs.prepare(p)


## Which giants an expedition has. Deterministic; also used by tests. `only` forces one kind.
static func choose(place: Dictionary, data: WorldData, only := "") -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([int(place.seed), "giants"])
	var tier := clampi(int(place.tier), 1, 3) - 1
	var i := all()
	var want: Array[String] = []
	if only != "":
		want.append(only)
	else:
		var huge := rng.randf() < float(i.huge[tier])
		var second := tier == 2 and rng.randf() < float(i.second)
		var legend := rng.randf() < float(i.legendary[tier])
		if huge:
			want.append(_draw(rng, place.kind, false, ""))
			if second:
				want.append(_draw(rng, place.kind, false, want[0]))
		if legend:
			want.append(_draw(rng, place.kind, true, ""))
	var out: Array = []
	for id in want:
		if id == "":
			continue
		var p := _settle(rng, id, place, data, out)
		if not p.is_empty():
			out.append(p)
	return out


static func _draw(rng: RandomNumberGenerator, land: String, legend: bool, not_this: String) -> String:
	var kinds: Dictionary = all().kinds
	var total := 0.0
	var fits := {}
	for id: String in kinds:
		var w := float(kinds[id].lands.get(land, 0.0))
		if bool(kinds[id].get("legend", false)) == legend and w > 0.0 and id != not_this:
			fits[id] = w
			total += w
	var t := rng.randf() * total
	for id: String in fits:
		t -= fits[id]
		if t <= 0.0:
			return id
	return ""


## Finds a home and a walkable round of places about it.
static func _settle(rng: RandomNumberGenerator, id: String, place: Dictionary, data: WorldData, others: Array) -> Dictionary:
	var def := Species.of(StringName(id))
	var info: Dictionary = all().kinds[id]
	var far := Regions.radius(int(place.tier)) * 1.1
	for attempt in 420:
		var at := Vector2.from_angle(rng.randf() * TAU) * far * sqrt(rng.randf_range(0.08, 1.0))
		if Vector2(at.x - data.settlement.x, at.y - data.settlement.z).length() < CAMP + 130.0:
			continue
		var fit := 0.0
		for b: int in def.biomes:
			fit += float(def.biomes[b]) * data.biome_weight(at.x, at.y, b)
		if fit < (0.45 if attempt < 220 else 0.0) or not _open(data, def, at):
			continue
		if others.any(func(o: Dictionary) -> bool: return Vector2(o.route[0][0] - at.x, o.route[0][2] - at.y).length() < 450.0):
			continue
		var route: Array = [_stop(data, at)]
		var last := at
		var n := 8
		var turn := rng.randf() * TAU
		for k in n:
			for shrink: float in [1.0, 0.8, 0.6, 0.45]:
				var a := turn + TAU * k / n + rng.randf_range(-0.2, 0.2)
				var q := at + Vector2.from_angle(a) * rng.randf_range(info.ranges[0], info.ranges[1]) * shrink
				if _open(data, def, q) and way_clear(data, def, last, q):
					route.append(_stop(data, q))
					last = q
					break
		while route.size() > 3 and not way_clear(data, def, last, at):   # The round has to close.
			route.pop_back()
			last = Vector2(route[-1][0], route[-1][2])
		if route.size() < (5 if attempt < 260 else 4):
			continue
		return {id = id, route = route, leg = 1, x = route[1][0], z = route[1][2], yaw = turn, hp = 1.0}
	return {}


static func _stop(data: WorldData, p: Vector2) -> Array:
	return [snappedf(p.x, 0.1), snappedf(data.height_at(p.x, p.y), 0.1), snappedf(p.y, 0.1)]


static func _open(data: WorldData, def: SpeciesDef, p: Vector2) -> bool:
	var h := data.height_at(p.x, p.y)
	return data.rim_at(p.x, p.y) < -55.0 and data.normal_at(p.x, p.y, 9.0).y > 0.86 and _dry(data, def, p.x, p.y, h) and _free(data, p.x, p.y, 34.0)


static func _dry(data: WorldData, def: SpeciesDef, x: float, z: float, h: float) -> bool:
	var wade := {&"fenstrider": 6.0, &"cinderwyrm": 0.05}.get(def.id, def.height * 0.13) as float
	return data.water_level_at(x, z, h) - h < wade


## Away from buildings and the camp.
static func _free(data: WorldData, x: float, z: float, gap: float) -> bool:
	if Vector2(x - data.settlement.x, z - data.settlement.z).length() < CAMP - 60.0:
		return false
	for p in data.pois:
		if absf(p.x - x) < gap and absf(p.z - z) < gap and p.type != "lode":
			return false
	for p in data.scenery:   # Fallen trunks, stone circles, bridges.
		if absf(p.x - x) < 17.0 and absf(p.z - z) < 17.0:
			return false
	for b in data.bridges:
		if Vector2(b.x - x, b.z - z).length() < float(b.length) * 0.5 + 9.0:
			return false
	return true


static func way_clear(data: WorldData, def: SpeciesDef, a: Vector2, b: Vector2) -> bool:
	var n := ceili(a.distance_to(b) / 12.0)
	var before := data.height_at(a.x, a.y)
	for i in range(1, n + 1):
		var p := a.lerp(b, float(i) / n)
		var h := data.height_at(p.x, p.y)
		if absf(h - before) > 6.8 or data.rim_at(p.x, p.y) > -40.0 or not _dry(data, def, p.x, p.y, h) or not _free(data, p.x, p.y, 24.0):
			return false
		before = h
	return true


## Whether a point lies on the round of a giant. New places must not come into being there.
func crosses(at: Vector2, gap := 45.0) -> bool:
	for p: Dictionary in plans:
		for i in p.route.size():
			var a: Array = p.route[i]
			var b: Array = p.route[(i + 1) % p.route.size()]
			if Geometry2D.get_closest_point_to_segment(at, Vector2(a[0], a[2]), Vector2(b[0], b[2])).distance_to(at) < gap:
				return true
	return false


## One look ahead while walking.
static func can_walk(data: WorldData, def: SpeciesDef, from: Vector3, to: Vector3) -> bool:
	var h := data.height_at(to.x, to.z)
	var away := Vector2(to.x - from.x, to.z - from.z).length()
	return absf(h - data.height_at(from.x, from.z)) < away * 0.72 and data.rim_at(to.x, to.z) < -10.0 and _dry(data, def, to.x, to.z, h) and _free(data, to.x, to.z, 20.0)


# ---------------------------------------------------------------- living

## After a new arrival or a loaded save: put them where they are.
func begin() -> void:
	for p: Dictionary in plans:
		add(p)
	signs.begin()
	if Session.arriving and not plans.is_empty():
		var line := String(all().kinds[plans[-1].id].rumour)
		get_tree().create_timer(16.0, false).timeout.connect(func() -> void: tell(line, "rumour"))


func add(p: Dictionary) -> Giant:
	var def := Species.of(StringName(p.id))
	var info: Dictionary = all().kinds[p.id]
	var h := Herd.new()
	h.key = "giant:" + String(p.id)
	h.def = def
	h.home = Vector3(p.route[0][0], p.route[0][1], p.route[0][2])
	var g := Giant.new()
	g.setup_giant(def, eco.data, eco, h, p, info)
	eco.add_child(g)
	h.members.append(g)
	g.place(Vector3(p.x, eco.data.height_at(p.x, p.z), p.z), p.yaw)
	g.health = def.health * float(p.hp)
	if p.get("dead", false):
		g.lie_dead()
	g.died.connect(eco._on_died)
	g.stepped.connect(signs.step.bind(g))
	g.struck_ground.connect(signs.scar.bind(g))
	g.called.connect(_on_called.bind(g))
	g.tree_exiting.connect(func() -> void:
		list.erase(g)
		eco.creatures.erase(g))
	list.append(g)
	eco.creatures.append(g)
	return g


## Says something once under a key, or always without one.
func tell(text: String, key := "") -> void:
	if key != "":
		if told.has(key):
			return
		told[key] = true
	if world.ready_to_play:
		world.hud.toast(text)


func _on_called(kind: String, g: Giant) -> void:
	if kind != "call" or not world.ready_to_play:
		return
	var p := world.player.global_position
	var d := g.global_position.distance_to(p)
	if d > 160.0 and d < 950.0 and not told.has("near:" + g.plan.id):
		tell(String(g.info.call) % PlaceInfo.bearing(Vector2(p.x, p.z), Vector2(g.global_position.x, g.global_position.z)), "call:" + g.plan.id)


## A roar empties the country around it.
func roared(g: Giant) -> void:
	world.rig.shake(clampf(1.4 - g.global_position.distance_to(eco.focus) / 140.0, 0.0, 1.0))
	_scare(g.global_position, 170.0)


func rumbled(_g: Giant) -> void:
	tell("The ground trembles under your feet. Move.", "tremble")


func _scare(at: Vector3, r: float) -> void:
	for h: Herd in eco._herds.values():
		if h != _flock and h.centre().distance_to(at) < r:
			h.alarm(at, eco.now, randf_range(5.0, 9.0))


func _physics_process(delta: float) -> void:
	if world == null or not world.ready_to_play or list.is_empty():
		return
	_timer -= delta
	if _timer > 0.0:
		return
	_timer = 1.0
	eco.hushed.clear()
	for g in list:
		if not g in eco.creatures:
			eco.creatures.append(g)
		if g.dead:
			continue
		var at := g.global_position
		if g.info.has("hush"):
			eco.hushed.append(Vector3(at.x, at.z, g.info.hush))
			if at.distance_to(eco.focus) < float(g.info.hush):
				tell("The birds have stopped. Nothing moves here that you can see.", "hush")
		if g.brain.target != null and not g.buried:
			_scare(at, 70.0)
		elif g.speed > 1.0 and not g.def.id in [&"elderhorn", &"shepherd"]:
			_scare(at, 40.0)
		if g.def.id == &"shepherd":
			_lead(g)
		_meet(g)


## The first clear look at one of them is a moment of its own.
func _meet(g: Giant) -> void:
	var key: String = g.plan.id
	var d := g.global_position.distance_to(eco.focus)
	if d < g.def.height * 9.0 + 60.0:
		tell(String(g.info.near), "near:" + key)
	if told.has("seen:" + key) or g.buried or d > g.def.height * 11.0:
		return
	if eco.player_looks_at(g.global_position + Vector3.UP * g.def.height * 0.6, 420.0):
		told["seen:" + key] = true
		g.plan.seen = true
		world.ambience.chime()
		world.hud.announce(g.def.title, "Legendary creature" if g.def.size_class == SpeciesDef.Size.LEGENDARY else "A giant of this land")


## Deer walk behind the Shepherd at night. Killing one of them is the only thing it does not forgive.
func _lead(g: Giant) -> void:
	if not eco.night or g.global_position.distance_to(eco.focus) > 300.0:
		return
	var at := g.global_position - g.forward() * 14.0
	at.y = eco.data.height_at(at.x, at.z)
	if _flock == null or _flock.alive() == 0 and not eco._herds.has(_flock.key):
		_flock = eco.spawn_group(Species.of(&"deer"), at, 5, "flock:shepherd")
		for m in _flock.members:
			m.died.connect(func(_c: Creature) -> void:
				if not g.dead and g.global_position.distance_to(eco.focus) < 200.0:
					g.brain.on_hurt(eco.player))
	_flock.home = at


# ---------------------------------------------------------------- saving

func to_dict() -> Dictionary:
	for g in list:
		g.plan.x = snappedf(g.global_position.x, 0.1)
		g.plan.z = snappedf(g.global_position.z, 0.1)
		g.plan.yaw = snappedf(g.yaw, 0.01)
		g.plan.hp = snappedf(g.health / g.def.health, 0.001)
	return {plans = plans.duplicate(true), told = told.keys(), signs = signs.to_dict()}


func from_dict(d: Dictionary) -> void:
	if Session.arriving:   # The land was reshaped by a newer version: the plan made for it counts.
		return
	plans = d.get("plans", [])
	for k: String in d.get("told", []):
		told[k] = true
	signs.from_dict(d.get("signs", {}))
