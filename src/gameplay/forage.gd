class_name Forage
extends Node3D
## Wild goods: what each biome offers, placed per 64 m chunk from the world seed. Taken plants grow back after some days.

const CHUNK := 64.0
const RING := 1
## item: [expected finds per chunk, pieces from, pieces to, days to regrow]
const TABLE := {
	WorldData.Biome.GRASSLAND: {yarrow = [1.6, 1, 3, 4], wild_onion = [1.3, 1, 3, 4], flax = [1.1, 1, 3, 5], blackberry = [0.9, 2, 5, 3], thyme = [1.0, 1, 2, 4], feather = [0.5, 1, 3, 3], honeycomb = [0.12, 1, 1, 9], grain = [0.4, 1, 3, 5]},
	WorldData.Biome.TEMPERATE: {greycap = [1.5, 1, 4, 3], chanterelle = [0.8, 1, 3, 4], morel = [0.8, 1, 2, 4], sage = [0.7, 1, 2, 4], wild_garlic = [1.0, 1, 4, 4], blackberry = [0.9, 2, 5, 3], branch = [1.8, 1, 2, 2], resin = [0.5, 1, 3, 5], nettle = [0.8, 1, 3, 3], honeycomb = [0.2, 1, 1, 9], elderberry = [0.6, 2, 5, 3]},
	WorldData.Biome.ANCIENT: {moonpetal = [0.22, 1, 2, 10], morel = [1.2, 1, 3, 4], chanterelle = [1.0, 1, 4, 4], resin = [0.9, 1, 3, 5], branch = [1.4, 1, 2, 2], gravecurrant = [0.35, 2, 4, 7], wild_garlic = [0.8, 1, 3, 4]},
	WorldData.Biome.DARK: {nightbell = [0.6, 1, 3, 8], greycap = [1.6, 2, 4, 3], gravecurrant = [0.6, 2, 4, 6], bone = [0.8, 1, 3, 6], branch = [1.4, 1, 3, 2], monster_eye = [0.02, 1, 1, 20]},
	WorldData.Biome.SWAMP: {fenroot = [0.9, 1, 3, 6], bogcap = [1.5, 1, 4, 4], reed_bundle = [1.4, 1, 2, 4], clay = [0.9, 1, 2, 5], nettle = [0.8, 1, 3, 3], bone = [0.3, 1, 2, 7]},
	WorldData.Biome.MOUNTAIN: {iron_ore = [0.9, 1, 3, 14], copper_ore = [0.5, 1, 3, 14], coal = [0.8, 2, 4, 12], quartz = [0.35, 1, 2, 16], silver_ore = [0.14, 1, 2, 24], thyme = [0.8, 1, 2, 4], horn = [0.1, 1, 1, 14]},
	WorldData.Biome.FROZEN: {frostmint = [1.0, 1, 3, 5], cloudberry = [0.8, 2, 5, 5], frost_crystal = [0.13, 1, 2, 20], branch = [0.6, 1, 2, 3], bone = [0.4, 1, 2, 8], coal = [0.3, 1, 3, 14]},
	WorldData.Biome.WASTELAND: {emberroot = [0.6, 1, 3, 7], sulphur = [0.9, 1, 4, 10], bloodstone = [0.16, 1, 2, 22], copper_ore = [0.6, 1, 3, 14], iron_ore = [0.5, 1, 3, 14], bone = [0.7, 1, 3, 8], old_coin = [0.05, 1, 3, 40]},
	WorldData.Biome.COAST: {seashell = [2.0, 1, 4, 3], driftwood = [1.4, 1, 2, 3], mussels = [1.4, 3, 8, 2], sea_fennel = [0.9, 1, 3, 4], clay = [0.4, 1, 2, 6]},
}
## Regions where other things grow than elsewhere in the same biome.
const LANDS := {
	jungle = {WorldData.Biome.ANCIENT: {redpaw = [1.5, 1, 3, 3], pepper = [0.45, 1, 2, 5], bogcap = [0.7, 1, 3, 4], resin = [0.9, 1, 3, 5], ghost_orchid = [0.07, 1, 1, 14], wild_garlic = [0.5, 1, 3, 4], branch = [1.0, 1, 2, 2], ironwood = [0.05, 1, 1, 20], amber = [0.05, 1, 1, 16], honeycomb = [0.2, 1, 1, 9]}},
	plains = {WorldData.Biome.GRASSLAND: {sunthread = [0.55, 1, 3, 6], yarrow = [1.6, 1, 3, 4], wild_onion = [1.3, 1, 3, 4], flax = [1.2, 1, 3, 5], thyme = [1.2, 1, 2, 4], feather = [0.7, 1, 3, 3], honeycomb = [0.16, 1, 1, 9], grain = [0.7, 1, 3, 5], fossil = [0.04, 1, 1, 20], old_coin = [0.05, 1, 3, 30]}},
	peaks = {WorldData.Biome.FROZEN: {snow_lotus = [0.045, 1, 1, 26], frost_crystal = [0.22, 1, 2, 20], frostmint = [0.8, 1, 3, 5], silver_ore = [0.16, 1, 2, 22], coal = [0.3, 1, 3, 14], bone = [0.3, 1, 2, 8]}, WorldData.Biome.MOUNTAIN: {silver_ore = [0.24, 1, 2, 22], gold_nugget = [0.05, 1, 1, 26], iron_ore = [0.9, 1, 3, 14], quartz = [0.5, 1, 2, 16], thyme = [0.6, 1, 2, 4], horn = [0.12, 1, 1, 14]}},
	temperate = {WorldData.Biome.TEMPERATE: {truffle = [0.10, 1, 2, 12]}}, ancient = {WorldData.Biome.ANCIENT: {truffle = [0.14, 1, 2, 12], amber = [0.05, 1, 1, 16]}}, wasteland = {WorldData.Biome.WASTELAND: {obsidian = [0.35, 1, 2, 16], fossil = [0.08, 1, 1, 20]}},
	mountain = {WorldData.Biome.MOUNTAIN: {gold_nugget = [0.05, 1, 1, 26], fossil = [0.06, 1, 1, 20]}}, swamp = {WorldData.Biome.SWAMP: {ghost_orchid = [0.04, 1, 1, 14]}}, coast = {WorldData.Biome.COAST: {amber = [0.07, 1, 1, 14]}},
}
const ORES: Array[StringName] = [&"obsidian", &"gold_nugget", &"star_iron", &"fossil", &"iron_ore", &"copper_ore", &"silver_ore", &"coal", &"quartz", &"bloodstone", &"frost_crystal", &"sulphur"]

var game: Gameplay
var data: WorldData
var taken: Dictionary[String, int] = {}   ## "cx,cz,index" -> day it was taken
var _chunks: Dictionary[Vector2i, Node3D] = {}
var _timer := 0.0
var _table: Dictionary = TABLE       ## What grows in this land.


func setup(g: Gameplay) -> void:
	game = g
	data = g.world.data
	var here: Dictionary = LANDS.get(Session.place.get("kind", ""), {})
	if not here.is_empty():
		_table = TABLE.duplicate()
		for b: int in here:
			_table[b] = here[b] if here[b].size() > 3 else TABLE[b].merged(here[b])   # A long list stands on its own, a short one is added.


func _process(delta: float) -> void:
	_timer -= delta
	if data == null or _timer > 0.0:
		return
	_timer = 0.12
	var p := game.world.player.global_position
	var c := Vector2i(floori(p.x / CHUNK), floori(p.z / CHUNK))
	for k: Vector2i in _chunks.keys():
		if maxi(absi(k.x - c.x), absi(k.y - c.y)) > RING + 1:
			_chunks[k].queue_free()
			_chunks.erase(k)
	for r in RING + 1:   # At most one new chunk per step, nearest first.
		for z in range(-r, r + 1):
			for x in range(-r, r + 1):
				var k := c + Vector2i(x, z)
				if not _chunks.has(k):
					_chunks[k] = _build(k)
					add_child(_chunks[k])
					return


## Every find of a chunk: [item, count, position, yaw, quality, index, regrow days]. Same seed, same list.
func finds(k: Vector2i) -> Array[Array]:
	var out: Array[Array] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([data.world_seed, k.x, k.y, 11])
	var idx := 0
	for b: int in _table:
		var share := data.biome_weight(k.x * CHUNK + 32.0, k.y * CHUNK + 32.0, b) if b < 8 else 1.0
		for id: String in _table[b]:
			var e: Array = _table[b][id]
			var n := int(e[0]) + (1 if rng.randf() < e[0] - floorf(e[0]) else 0)
			for i in n:
				idx += 1
				var x := (k.x + rng.randf()) * CHUNK
				var z := (k.y + rng.randf()) * CHUNK
				var count := rng.randi_range(e[1], e[2])
				var yaw := rng.randf() * TAU
				var q := clampf(rng.randfn(0.42, 0.17), 0.05, 0.95)
				var chance := rng.randf()
				if chance > share:
					continue
				var h := data.height_at(x, z)
				if data.biome_at(x, z, h) != b or h < 0.3 or data.water_level_at(x, z, h) > h + 0.02 or data.normal_at(x, z, 1.0).y < 0.75:
					continue
				if Vector2(x - data.settlement.x, z - data.settlement.z).length() < 40.0:
					continue
				out.append([StringName(id), count, Vector3(x, h, z), yaw, q, idx, e[3]])
	return out


## Fallen trunks for the sawmill. Own random numbers, so the older finds stay where they are.
const LOGS := {WorldData.Biome.TEMPERATE: 1.5, WorldData.Biome.ANCIENT: 1.2, WorldData.Biome.DARK: 1.0, WorldData.Biome.GRASSLAND: 0.25}


func _logs(k: Vector2i) -> Array[Array]:
	var out: Array[Array] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([data.world_seed, k.x, k.y, 23])
	for i in 2:
		var x := (k.x + rng.randf()) * CHUNK
		var z := (k.y + rng.randf()) * CHUNK
		var yaw := rng.randf() * TAU
		var q := clampf(rng.randfn(0.45, 0.15), 0.1, 0.9)
		var chance := rng.randf() * 2.0
		var h := data.height_at(x, z)
		if chance < LOGS.get(data.biome_at(x, z, h), 0.0) and h > 0.3 and data.water_level_at(x, z, h) < h and data.normal_at(x, z, 1.0).y > 0.85 and Vector2(x - data.settlement.x, z - data.settlement.z).length() > 75.0:
			out.append([&"log", 1, Vector3(x, h, z), yaw, q, 900 + i, 6])
	return out


func _build(k: Vector2i) -> Node3D:
	var root := Node3D.new()
	var day := game.world.env.day
	for f in finds(k) + _logs(k):
		var key := "%d,%d,%d" % [k.x, k.y, f[5]]
		if taken.has(key):
			if day - taken[key] < f[6]:
				continue
			taken.erase(key)
		var ore: bool = f[0] in ORES
		var p := Pickup.create(game, ItemStack.make(f[0], f[1], f[4]), 2.0 if ore else (1.5 if Items.of(f[0]).weight < 0.3 else 1.1))
		p.position = f[2] - Vector3(0, 0.05 if ore else 0.0, 0)
		var n := data.normal_at(f[2].x, f[2].z, 0.6)
		p.basis = Basis(Quaternion(Vector3.UP, n)) * Basis(Vector3.UP, f[3]) if n.y < 0.9999 else Basis(Vector3.UP, f[3])
		p.hold = 1.3 if ore else 0.0
		p.taken.connect(func() -> void:
			taken[key] = game.world.env.day
			if Items.of(f[0]).category in [&"ingredient", &"plant"]:
				game.count("gathered"))
		if f[0] == &"nightbell":   # Opens only after dark.
			p.night_only = true
			p.add_to_group("night_plants")
			p.visible = game.is_night()
		root.add_child(p)
	return root
