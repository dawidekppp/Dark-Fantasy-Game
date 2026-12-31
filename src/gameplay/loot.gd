class_name Loot
extends Node3D
## Lost goods at ruins, camps and wrecks. Things lie around in the open or in crates that have to be opened.
## What was taken stays gone.

const RANGE := 170.0
## place type -> [loose finds, crates, common, rare]
const PLACES := {
	ruin_tower = [4, 2, {old_coin = 5, bone = 3, candle = 2, silver_ring = 2, rope = 2, knife = 1.5, recipe_page = 1.5, formula_page = 1.5}, {idol = 3, rune_tablet = 2, funeral_mask = 1.4, old_kings_crown = 0.15}],
	ruin_arch = [3, 1, {old_coin = 5, bone = 2, silver_ring = 1.5, quartz = 1}, {rune_tablet = 3, statue = 2.5, marble_bust = 1.2, idol = 2}],
	ruin_cabin = [4, 2, {rope = 2, candle = 3, salt = 3, blanket = 2, hatchet = 1.2, lantern_oil = 2, firewood = 2, recipe_page = 2.5, formula_page = 2.5, bandage = 2}, {strongbox = 3, silver_ring = 2, honeycomb = 1}],
	camp = [3, 1, {bandage = 2, rope = 2, blanket = 2, knife = 1.5, pepper = 1.2, recipe_page = 2, formula_page = 2, hide = 1.5, firewood = 2}, {strongbox = 1.5, wolf_pelt = 2, silver_ring = 1}],
	stone_circle = [3, 0, {old_coin = 3, bone = 3, moonpetal = 2, quartz = 2}, {idol = 3, bloodstone = 2, rune_tablet = 2, funeral_mask = 1}],
	shipwreck = [5, 3, {rope = 3, seashell = 2, old_coin = 3, lantern_oil = 2, salt = 3, pepper = 2, driftwood = 2}, {strongbox = 3, marble_bust = 1.5, silver_ring = 2, old_kings_crown = 0.1}],
	ruin_house = [3, 1, {candle = 2, blanket = 1.5, rope = 2, old_coin = 3, recipe_page = 2, formula_page = 2, knife = 1}, {silver_ring = 2, strongbox = 1.5, marble_bust = 1}],
	temple = [5, 2, {old_coin = 4, bone = 3, candle = 2, silver_ring = 1.5, formula_page = 2}, {idol = 3, funeral_mask = 2.5, rune_tablet = 3, statue = 1.5, old_kings_crown = 0.4}],
	graveyard = [3, 0, {bone = 4, candle = 2, old_coin = 2, nightbell = 1.5}, {silver_ring = 2, funeral_mask = 1}],
	battlefield = [6, 1, {knife = 2.5, bone = 3, old_coin = 3, bandage = 1.5, hatchet = 1.5}, {silver_ring = 2, strongbox = 1.5}],
	watchtower = [2, 1, {lantern_oil = 2, rope = 2, firewood = 2, bandage = 1.5}, {strongbox = 1, silver_ring = 1}],
	giant_bones = [5, 0, {bone = 5, tusk = 1.5, claw = 1.5}, {ancient_scale = 2, monster_eye = 1}],
	shrine = [2, 0, {candle = 4, old_coin = 3, yarrow = 2}, {idol = 1, silver_ring = 1}],
	castle = [9, 5, {old_coin = 5, knife = 2, bandage = 1.5, candle = 2, silver_ring = 2, recipe_page = 1.5, formula_page = 1.5}, {strongbox = 3, funeral_mask = 1.5, statue = 1.5, short_sword = 2, old_kings_crown = 0.6, idol = 1.5}],
	lost_village = [7, 3, {candle = 3, blanket = 2, rope = 2, old_coin = 3, wooden_bowl = 2, recipe_page = 3, formula_page = 2, bandage = 1.5}, {silver_ring = 3, strongbox = 2, keepsake_chest = 1, marble_bust = 1}],
	lighthouse = [3, 1, {lantern_oil = 4, rope = 3, seashell = 2, candle = 2}, {strongbox = 2, silver_ring = 2}],
	mine = [7, 3, {iron_ore = 5, copper_ore = 3, coal = 4, rope = 1.5, quartz = 2}, {silver_ore = 4, bloodstone = 2, strongbox = 1, rune_tablet = 0.6}],
	lab_ruin = [6, 2, {formula_page = 5, quartz = 2, nightbell = 1.5, fenroot = 2, spirit = 2}, {healing_potion = 2, night_drops = 1, frost_ink = 1, moon_elixir = 0.4, bloodstone = 1.5}],
	great_tree = [6, 0, {moonpetal = 3, nightbell = 3, honeycomb = 2, bone = 1.5}, {idol = 2, rune_tablet = 2, heartwood = 3}],
	nest = [7, 0, {bone = 5, claw = 3, feather = 3, tusk = 1.5}, {monster_eye = 3, ancient_scale = 3, silver_ring = 1}],
	crystals = [8, 0, {quartz = 5, frost_crystal = 2}, {frost_crystal = 4, bloodstone = 3}],
	aqueduct = [3, 1, {old_coin = 4, quartz = 1.5, rope = 1}, {marble_bust = 1.5, statue = 1.5, rune_tablet = 1}],
	landing = [2, 0, {rope = 2, driftwood = 3, lantern_oil = 1.5}, {silver_ring = 1}],
	hamlet = [0, 0, {}, {}], farmstead = [0, 0, {}, {}], merchant_camp = [0, 0, {}, {}],   # People live here.
}
## Distance from the middle: outside the walls of the larger places.
const RING := {temple = [11.0, 20.0], ruin_house = [5.5, 11.0], watchtower = [4.5, 9.0], battlefield = [3.0, 20.0], graveyard = [4.0, 13.0], giant_bones = [5.0, 18.0], cave_rock = [10.0, 18.0], cave_ice = [10.0, 18.0], cave_sea = [10.0, 18.0],
	castle = [9.0, 19.0], lost_village = [5.0, 23.0], lighthouse = [6.2, 11.0], mine = [21.0, 29.0], lab_ruin = [7.5, 12.0], great_tree = [8.0, 13.0], nest = [1.5, 8.0], crystals = [4.0, 13.0], aqueduct = [4.0, 18.0]}
const ANYWHERE := [2, 1, {old_coin = 3, bone = 2, rope = 1.5, candle = 1.5, recipe_page = 1.2, formula_page = 1.2}, {idol = 2, silver_ring = 2, strongbox = 1}]

const LANDS := "res://data/expeditions/place_loot.json"
const ORE_HOLD := 1.3

var luck := 0.0                     ## Added to the chance of a rare find (deep expeditions).
var wealth := 1.0                   ## Times the chance of a rare find: little near the road, much in deadly lands.
var treasures: Dictionary = {}      ## Rare finds of the region, mixed with those of the place.
var game: Gameplay
var data: WorldData
var taken: Dictionary[String, bool] = {}
var _live: Dictionary[String, Node3D] = {}
var _timer := 0.0
var _more: Dictionary = {}          ## Places of the expedition lands: {loose, crates, ring, common, rare, chests}


static func wealth_of(danger: int) -> float:
	return [0.25, 0.25, 0.5, 0.75, 1.0, 1.2, 1.4][clampi(danger, 0, 6)]


func setup(g: Gameplay) -> void:
	game = g
	data = g.world.data
	_more = JSON.parse_string(FileAccess.get_file_as_string(LANDS))


func _process(delta: float) -> void:
	_timer -= delta
	if data == null or _timer > 0.0:
		return
	_timer = 0.6
	var f := game.world.player.global_position
	for p in data.pois:
		if p.type in ["settlement", "arrival"]:
			continue
		var d := Vector2(p.x - f.x, p.z - f.z).length()
		if d < RANGE and not _live.has(p.id):
			_live[p.id] = _build(p)
			add_child(_live[p.id])
		elif d > RANGE + 60.0 and _live.has(p.id):
			_live[p.id].queue_free()
			_live.erase(p.id)


static func _pick(d: Dictionary, rng: RandomNumberGenerator) -> StringName:
	var total := 0.0
	for k: String in d:
		total += d[k]
	var t := rng.randf() * total
	for k: String in d:
		t -= d[k]
		if t <= 0.0:
			return StringName(k)
	return StringName(d.keys()[0])


func _roll(t: Array, rng: RandomNumberGenerator, rare: float) -> ItemStack:
	var good := rng.randf() < rare * wealth + luck
	var local := rng.randf() < 0.4 and not treasures.is_empty()
	var id := _pick((treasures if local else t[3]) if good else t[2], rng)
	var n := rng.randi_range(2, 6) if id == &"old_coin" else (rng.randi_range(1, 3) if Items.of(id).value < 12.0 else 1)
	return ItemStack.make(id, n, clampf(rng.randfn(0.5, 0.2), 0.05, 1.0))


func _build(p: Dictionary) -> Node3D:
	var root := Node3D.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([data.world_seed, p.id, "loot"])
	if p.has("item"):
		_deposit(root, p, rng)
	if p.type == "lode":
		return root
	if p.has("sea"):
		SeaPlaces.fill(self, root, p, rng)
		return root
	var t: Array = PLACES.get(p.type, ANYWHERE)
	var more: Dictionary = _more.get(p.type, {})
	if not more.is_empty():
		t = [int(more.loose), int(more.crates), more.common, more.rare]
	if p.has("extra"):   # The great place of an expedition holds more chests.
		t = t.duplicate()
		t[1] += int(p.extra)
	for i in int(t[0]) + int(t[1]):
		var a := rng.randf() * TAU
		var ring: Array = more.get("ring", RING.get(p.type, [2.6, 8.5]))
		var r := rng.randf_range(ring[0], ring[1])
		var pos := Vector3(p.x + cos(a) * r, 0, p.z + sin(a) * r)
		pos.y = data.height_at(pos.x, pos.z)
		var key := "%s:%d" % [p.id, i]
		var crate: bool = i >= t[0]
		if crate:
			var goods: Array[ItemStack] = []
			for k in rng.randi_range(2, 4):
				goods.append(_roll(t, rng, 0.55 if p.get("heart", false) else 0.28))
			if data.water_level_at(pos.x, pos.z, pos.y) < pos.y + 0.3:
				_crate(root, key, pos, a, goods)
		else:
			var s := _roll(t, rng, 0.22)
			if not taken.has(key) and data.water_level_at(pos.x, pos.z, pos.y) < pos.y + 0.3:
				_lay(root, key, s, pos, rng.randf() * TAU)
	var n := 0
	for c: Array in more.get("chests", []):   # The good ones stand where somebody put them: [x, z, height above the ground, yaw].
		var v := Vector2(p.x, p.z) + Vector2(c[0], c[1]).rotated(-float(p.rot))
		var goods: Array[ItemStack] = []
		if more.has("prize") and n == 0:
			var prize := _pick(more.prize, rng)
			if prize != &"nothing":
				goods.append(ItemStack.make(prize, 1, clampf(rng.randfn(0.7, 0.15), 0.3, 1.0)))
		while goods.size() < 3 + (1 if rng.randf() < 0.4 else 0):
			goods.append(_roll(t, rng, 0.6))
		_crate(root, "%s:c%d" % [p.id, n], Vector3(v.x, data.height_at(v.x, v.y) + float(c[2]), v.y), float(p.rot) + float(c[3]), goods)
		n += 1
	return root


## A rich spot: many pieces of one thing close together.
func _deposit(root: Node3D, p: Dictionary, rng: RandomNumberGenerator) -> void:
	var id := StringName(p.item)
	var ore := id in Forage.ORES
	for i in int(p.amount):
		var a := i * TAU / int(p.amount) + rng.randf_range(-0.3, 0.3)
		var r := rng.randf_range(1.5, 5.5)
		var pos := Vector3(p.x + cos(a) * r, 0, p.z + sin(a) * r)
		pos.y = data.height_at(pos.x, pos.z)
		var s := ItemStack.make(id, rng.randi_range(p.pieces[0], p.pieces[1]), clampf(rng.randfn(0.58 + luck, 0.14), 0.15, 1.0))
		var key := "%s:%d" % [p.id, i]
		if taken.has(key) or data.water_level_at(pos.x, pos.z, pos.y) > pos.y + 0.3:
			continue
		var found := _lay(root, key, s, pos - Vector3(0, 0.05 if ore else 0.0, 0), rng.randf() * TAU)
		if ore:
			found.hold = ORE_HOLD
			found.scale = Vector3.ONE * 1.6
		found.taken.connect(func() -> void: game.count("gathered"))


func _lay(root: Node3D, key: String, s: ItemStack, pos: Vector3, yaw: float) -> Pickup:
	var p := Pickup.create(game, s, 1.25 if s.def().weight < 0.5 else 1.0)
	p.position = pos
	p.rotation.y = yaw
	p.taken.connect(func() -> void: taken[key] = true)
	root.add_child(p)
	return p


func _crate(root: Node3D, key: String, pos: Vector3, yaw: float, goods: Array[ItemStack]) -> void:
	var c: Node3D = (load("res://assets/models/shop/loot_crate.glb") as PackedScene).instantiate()
	MaterialLibrary.apply(c)
	c.position = pos - Vector3(0, 0.06, 0)
	c.rotation.y = yaw
	root.add_child(c)
	var solid := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(1.1, 0.62, 0.8)
	cs.shape = b
	cs.position.y = 0.31
	solid.add_child(cs)
	c.add_child(solid)
	var lid: Node3D = c.find_child("lid*", true, false)
	var fill := func() -> void:
		for i in goods.size():
			var k := "%s:%d" % [key, i]
			if not taken.has(k):
				var spot := Vector3(-0.36 + 0.24 * i, 0.36, 0.08 * (1 if i % 2 else -1))
				_lay(root, k, goods[i], c.transform * spot, yaw + i)
	if taken.has(key):
		lid.rotation.x = -1.9
		fill.call()
		return
	var h := Hotspot.make(c, Vector3(1.15, 0.8, 0.9), Vector3(0, 0.4, 0), func() -> String: return "Pry open the crate", Callable(), c)
	h.hold = 0.8
	h.action = func() -> void:
		taken[key] = true
		game.count("chests")
		h.queue_free()
		create_tween().tween_property(lid, "rotation:x", -1.9, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		fill.call()
		game.sound(&"crate", c.global_position)
