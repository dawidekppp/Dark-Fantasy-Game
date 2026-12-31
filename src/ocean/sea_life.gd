class_name SeaLife
extends RefCounted
## Decides which sea animals live where, by the seed of the land. Table: data/ocean/life.json.
## Kills are remembered for the length of the stay, everything else follows from the seed and the time of day.

const PATH := "res://data/ocean/life.json"
static var _table: Dictionary = {}

var ocean: Ocean
var eco: Ecosystem
var data: WorldData
var lost: Dictionary[String, int] = {}         ## Group key -> killed.
var _live: Dictionary[String, Herd] = {}


static func table() -> Dictionary:
	if _table.is_empty():
		_table = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	return _table


static func habitat(id: StringName) -> Dictionary:
	return table().get(String(id), {})


func _init(o: Ocean) -> void:
	ocean = o
	eco = o.world.creatures
	data = o.world.data


func refresh(focus: Vector3, hushed: bool) -> void:
	for key: String in _live.keys():
		var h := _live[key]
		var reach: float = habitat(h.def.id).range
		if h.members.is_empty() or Vector2(h.centre().x - focus.x, h.centre().z - focus.z).length() > reach * 1.45:
			for m: Creature in h.members.duplicate():
				m.queue_free()
			_live.erase(key)
	if hushed or not ocean.wet:
		return
	for id: String in table():
		var t: Dictionary = table()[id]
		if not t.has("cell"):
			continue   # Legends have their own rules.
		var cell: float = t.cell
		var c := Vector2i(floori(focus.x / cell), floori(focus.z / cell))
		for z in range(c.y - 1, c.y + 2):
			for x in range(c.x - 1, c.x + 2):
				var key := "sea:%s:%d,%d" % [id, x, z]
				if not _live.has(key) and _live.size() < 14:
					_try(key, StringName(id), t, Vector2i(x, z), focus)
	if habitat(&"eel").has("dens"):   # Eels live in wrecks and ruins.
		for p in data.pois:
			if not p.type in habitat(&"eel").dens or _live.has("den:" + p.id) or lost.get("den:" + p.id, 0) > 0:
				continue
			var away := Vector2(p.x - focus.x, p.z - focus.z).length()
			if away < 95.0 and hash([data.world_seed, p.id, "eel"]) % 100 < 62:
				var side := Vector2.from_angle(hash(p.id) % 628 * 0.01) * 6.5
				var at := Vector3(p.x + side.x, 0, p.z + side.y)
				at.y = data.height_at(at.x, at.z) + 0.9
				spawn(Species.of(&"eel"), at, 1, "den:" + p.id)


func _try(key: String, id: StringName, t: Dictionary, k: Vector2i, focus: Vector3) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([data.world_seed, key, eco.env.day, int(eco.env.hour / 6.0)])
	var cell: float = t.cell
	var x := (k.x + rng.randf_range(0.15, 0.85)) * cell
	var z := (k.y + rng.randf_range(0.15, 0.85)) * cell
	var away := Vector2(x - focus.x, z - focus.z).length()
	if away > float(t.range) or away < 26.0 or rng.randf() > float(t.chance) * (1.5 if ocean.region == "deep" else 1.0):
		return
	var depth := SeaFloor.depth_at(data, x, z)
	if depth < t.floor[0] or depth > t.floor[1]:
		return
	var n: int = rng.randi_range(int(t.group[0]), int(t.group[1])) - lost.get(key, 0)
	if n > 0:
		spawn(Species.of(id), Vector3(x, -clampf(rng.randf_range(t.swims[0], t.swims[1]), 1.0, depth - 1.0), z), n, key)


func spawn(def: SpeciesDef, at: Vector3, count: int, key := "") -> Herd:
	var h := Herd.new()
	h.key = key if key != "" else "sea:x%d" % (randi() % 1000000)
	h.def = def
	h.home = at
	_live[h.key] = h
	for i in count:
		var c := make(def)
		c.setup(def, def.models[i % def.models.size()], data, eco, h, randf_range(0.9, 1.12) if not def.is_giant() else 1.0)
		enlist(c, h)
		c.place(at + Vector3(cos(i * 2.4), 0.15 * i, sin(i * 2.4)) * (1.0 + float(habitat(def.id).length)) * sqrt(i), randf() * TAU)
	return h


func make(def: SpeciesDef) -> SeaCreature:
	match def.id:
		&"megalodon": return Megalodon.new()
		&"kraken": return Kraken.new()
	return SeaCreature.new()


## Into the common list, so that blades, the journal and the music know about it.
func enlist(c: SeaCreature, h: Herd) -> void:
	eco.add_child(c)
	h.members.append(c)
	eco.creatures.append(c)
	c.died.connect(func(_who: Creature) -> void:
		lost[h.key] = lost.get(h.key, 0) + 1
		SeaFx.blood(eco, c.global_position, clampf(c.length * 0.4, 1.0, 6.0))
		eco.creature_died.emit(c))
	c.tree_exiting.connect(func() -> void:
		eco.creatures.erase(c)
		h.members.erase(c))
