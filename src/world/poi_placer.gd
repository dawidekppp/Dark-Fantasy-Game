class_name PoiPlacer
extends RefCounted
## Chooses the settlement site and scatters points of interest where the terrain suits them.

const B := WorldData.Biome
## type: [count, minimum spacing, min normal.y over 7 m, allowed biomes, names]. Order matters: early types get first pick.
const TYPES := {
	hamlet = [2, 1800.0, 0.965, [B.GRASSLAND, B.TEMPERATE, B.COAST], ["Saltmere", "Gullhythe", "Netmend", "Wrackford"]],
	temple = [2, 1500.0, 0.95, [B.ANCIENT, B.WASTELAND, B.DARK], ["Temple of the Sunken Eye", "The Hollow Choir", "Sanctum of Roots", "House of the Last Vigil"]],
	giant_bones = [2, 1600.0, 0.94, [B.WASTELAND, B.FROZEN, B.SWAMP], ["The Fallen Titan", "Ribs of the Old One", "Whalebone Field", "The Long Skull"]],
	cave_rock = [4, 900.0, 0.93, [B.MOUNTAIN, B.TEMPERATE, B.WASTELAND], ["Echo Hollow", "The Bear's Throat", "Gravemouth", "Miner's Folly", "The Low Door", "Cinder Cave"]],
	cave_ice = [2, 900.0, 0.92, [B.FROZEN], ["The Blue Throat", "Rimeheart Cave", "Winter's Mouth"]],
	cave_sea = [2, 1200.0, 0.92, [B.COAST], ["Smuggler's Gullet", "The Brine Door", "Drowned Hollow"]],
	farmstead = [4, 700.0, 0.965, [B.GRASSLAND], ["Barrow Farm", "The Widow's Acre", "Hollin Farm", "Blackfurrow", "Rook Farm", "The Lost Tithe"]],
	watchtower = [5, 1000.0, 0.955, [B.GRASSLAND, B.TEMPERATE, B.MOUNTAIN, B.WASTELAND, B.FROZEN], ["North Watch", "Crow's Post", "Lantern Watch", "Old Sentinel", "Far Beacon", "Hale's Lookout"]],
	merchant_camp = [3, 1400.0, 0.96, [B.GRASSLAND, B.TEMPERATE, B.WASTELAND], ["Crossroads Camp", "The Pedlars' Rest", "Tin Kettle Camp", "Caravan Halt"]],
	ruin_tower = [5, 700.0, 0.955, [B.GRASSLAND, B.TEMPERATE, B.DARK, B.WASTELAND, B.FROZEN], ["Broken Watch", "Hollow Tower", "Raven's Keep", "The Last Beacon", "Gallows Spire", "Widow's Watch"]],
	ruin_arch = [5, 650.0, 0.95, [B.TEMPERATE, B.ANCIENT, B.DARK, B.WASTELAND, B.GRASSLAND], ["Fallen Gate", "Pilgrim's Arch", "Gate of Ash", "The Severed Wall", "Old Toll Gate", "Kingless Gate", "Moss Gate"]],
	stone_circle = [5, 800.0, 0.95, [B.ANCIENT, B.GRASSLAND, B.DARK, B.FROZEN, B.SWAMP], ["The Listening Stones", "Nine Sisters", "Hag's Ring", "Stones of the Drowned", "Winter Circle", "The Silent Court"]],
	graveyard = [3, 1100.0, 0.955, [B.DARK, B.TEMPERATE, B.GRASSLAND], ["Potter's Rest", "The Quiet Rows", "Gallowmere Graves", "Mothers' Field"]],
	battlefield = [2, 1500.0, 0.955, [B.GRASSLAND, B.WASTELAND, B.DARK], ["The Red Furrow", "Field of Broken Oaths", "Last Stand Ridge"]],
	swamp_hut = [4, 500.0, 0.96, [B.SWAMP], ["Leech Gatherer's Hut", "The Stilted House", "Mother Sedge", "Drowned Homestead", "Eel Trapper's"]],
	ruin_cabin = [5, 500.0, 0.965, [B.TEMPERATE, B.DARK, B.ANCIENT, B.FROZEN], ["Trapper's Rest", "Abandoned Cabin", "Charburner's Hut", "The Empty Hearth", "Witchwood Cabin", "Rotting Lodge", "Hunter's Folly", "Last Shelter", "Collapsed Hut"]],
	ruin_house = [5, 600.0, 0.97, [B.TEMPERATE, B.DARK, B.GRASSLAND, B.WASTELAND], ["The Burned House", "Emptied Homestead", "Old Miller's House", "Three Chimneys", "The Door That Stands", "Gutted Hall"]],
	shrine = [6, 600.0, 0.96, [B.GRASSLAND, B.TEMPERATE, B.MOUNTAIN, B.DARK, B.WASTELAND], ["Wayfarer's Shrine", "Shrine of Small Mercies", "The Weeping Stone", "Candle Shrine", "Shrine of the Road", "The Kneeling Saint", "Hunter's Shrine"]],
	camp = [7, 500.0, 0.97, [B.GRASSLAND, B.TEMPERATE, B.WASTELAND, B.FROZEN, B.DARK, B.MOUNTAIN], ["Cold Camp", "Deserted Camp", "Pedlar's Camp", "Ashen Firepit", "Lost Expedition", "Prospector's Camp", "Lonely Camp", "Forsaken Camp", "Scout's Camp"]],
	shipwreck = [3, 900.0, 0.90, [B.COAST], ["Wreck of the Marrow", "The Drowned Maiden", "Wreck of the Pale Gull", "Broken Keel"]],
	# Added in version 0.4. New kinds go at the end: earlier places then keep their positions in every world.
	castle = [1, 3000.0, 0.95, [B.GRASSLAND, B.TEMPERATE, B.DARK, B.WASTELAND], ["Castle Morrow", "Harrowgate Keep", "The Widow's Castle"]],
	lost_village = [1, 2500.0, 0.962, [B.GRASSLAND, B.TEMPERATE, B.DARK], ["Nether Hollow", "Ashby-under-Wood", "Lastings"]],
	lighthouse = [1, 2500.0, 0.93, [B.COAST, B.GRASSLAND, B.TEMPERATE], ["The Pale Light", "Gannet Light", "Widow's Lamp"]],
	mine = [2, 1500.0, 0.93, [B.MOUNTAIN, B.WASTELAND, B.TEMPERATE], ["Deepdelve Mine", "The Red Shaft", "Old Copper Mine", "Hob's Luck"]],
	lab_ruin = [1, 2500.0, 0.955, [B.DARK, B.ANCIENT, B.WASTELAND], ["The Glass House", "Ormund's Laboratory", "House of Vapours"]],
	great_tree = [1, 2500.0, 0.945, [B.ANCIENT, B.DARK], ["The Hollow King", "Grandmother Oak", "The Tree That Listens"]],
	nest = [3, 1200.0, 0.945, [B.WASTELAND, B.FROZEN, B.DARK, B.SWAMP, B.MOUNTAIN], ["The Brood Nest", "Bonecradle", "The Warm Hollow", "Claw Roost", "Eggmother's Bed"]],
	crystals = [3, 1100.0, 0.93, [B.WASTELAND, B.FROZEN, B.MOUNTAIN], ["The Singing Stones", "Shardfield", "Winter's Teeth", "The Blue Garden"]],
	aqueduct = [1, 2500.0, 0.955, [B.GRASSLAND, B.TEMPERATE, B.WASTELAND], ["The Dry Aqueduct", "Kings' Water", "The Long Arches"]],
	landing = [4, 900.0, 0.90, [B.GRASSLAND, B.TEMPERATE, B.DARK, B.ANCIENT, B.MOUNTAIN, B.WASTELAND], ["Old Landing", "Eelman's Landing", "Reed Landing", "Ferry Stone", "Still Landing", "The Mooring"]],
}
## Radius around a place that stays free of trees.
const CLEARING := {arrival = 17.0, settlement = 92.0, hamlet = 46.0, temple = 30.0, giant_bones = 24.0, farmstead = 40.0, merchant_camp = 24.0, ruin_tower = 15.0, stone_circle = 16.0, ruin_arch = 13.0, shipwreck = 16.0,
	graveyard = 20.0, battlefield = 26.0, cave_rock = 17.0, cave_ice = 17.0, cave_sea = 17.0, watchtower = 13.0, swamp_hut = 11.0, ruin_house = 12.0,
	castle = 38.0, lost_village = 44.0, lighthouse = 15.0, mine = 20.0, lab_ruin = 15.0, great_tree = 17.0, nest = 14.0, crystals = 15.0, aqueduct = 24.0, landing = 7.0}

## Ground levelled for buildings: flat radius, then the width over which it blends into the land.
const PADS := {hamlet = Vector2(30, 24), temple = Vector2(19, 18), giant_bones = Vector2(9, 14), farmstead = Vector2(28, 24), merchant_camp = Vector2(13, 12), ruin_tower = Vector2(7, 9), watchtower = Vector2(7, 9), stone_circle = Vector2(10, 12),
	graveyard = Vector2(13, 12), ruin_house = Vector2(6.5, 9), ruin_cabin = Vector2(5, 8), camp = Vector2(5, 7), shrine = Vector2(2.5, 5), ruin_arch = Vector2(7, 9), cave_rock = Vector2(16, 16), cave_ice = Vector2(16, 16), cave_sea = Vector2(15, 14),
	castle = Vector2(27, 26), lost_village = Vector2(30, 26), lighthouse = Vector2(7, 10), mine = Vector2(21, 17), lab_ruin = Vector2(8.5, 10), great_tree = Vector2(9, 12), nest = Vector2(7, 9), crystals = Vector2(4, 10), aqueduct = Vector2(4, 8)}

var _w: WorldData
var _rng := RandomNumberGenerator.new()


func _init(w: WorldData) -> void:
	_w = w
	_rng.seed = hash([w.world_seed, "poi"])


## Flattest dry spot near the first grassland anchor, preferring a river within walking distance.
func place_settlement(around: Vector2) -> void:
	var best := -INF
	var pos := around
	for k in 900:
		var a := _rng.randf() * TAU
		var p := around + Vector2(cos(a), sin(a)) * 1100.0 * sqrt(_rng.randf())
		var h := _w.height_at(p.x, p.y)
		if h < 7.0 or h > 90.0 or _w.lake_at(p.x, p.y) >= 0:
			continue
		var grass := _w.biome_weight(p.x, p.y, B.GRASSLAND)
		if grass < 0.75:
			continue
		var spread := 0.0
		var river := 1e9
		var wet := false
		for i in 12:
			var q := p + Vector2.from_angle(i * TAU / 12.0) * (45.0 if i % 2 == 0 else 95.0)
			var hq := _w.height_at(q.x, q.y)
			spread += absf(hq - h)
			river = minf(river, _w.river_at(q.x, q.y).x)
			wet = wet or hq < 3.0 or _w.lake_at(q.x, q.y) >= 0
		var own := _w.river_at(p.x, p.y).x
		if wet or minf(own, river) < 1.0 or own < 85.0:
			continue
		var score := -spread + (28.0 if river < 60.0 else 0.0)
		if score > best:
			best = score
			pos = p
	if best == -INF:
		push_warning("No ideal settlement site for seed %d, using the anchor" % _w.world_seed)
	_w.settlement = Vector3(pos.x, maxf(_w.height_at(pos.x, pos.y), 4.0), pos.y)
	_w.settlement_rot = _rng.randf() * TAU
	_w.pois.append({id = "settlement", type = "settlement", name = "Hollowmere", x = pos.x, z = pos.y, rot = _w.settlement_rot})


func place_points_of_interest() -> void:
	for type: String in TYPES:
		var def: Array = TYPES[type]
		var names: Array = def[4].duplicate()
		var placed := 0
		for attempt in 5000:
			if placed >= def[0]:
				break
			var x := _rng.randf_range(-3700.0, 3700.0)
			var z := _rng.randf_range(-3700.0, 3400.0)
			if type == "landing" and not _w.lakes.is_empty():   # Walk outwards from the middle of some lake to its shore.
				var l: Dictionary = _w.lakes[_rng.randi() % _w.lakes.size()]
				var way := Vector2.from_angle(_rng.randf() * TAU)
				var shore := Vector2(l.cx, l.cz)
				for i in 160:
					if _w.lake_at(shore.x, shore.y) < 0 and i > 4:
						break
					shore += way * 6.0
				x = shore.x + way.x * 5.0
				z = shore.y + way.y * 5.0
			if _w.rim_at(x, z) > -90.0:
				continue
			var h := _w.height_at(x, z)
			if not _w.biome_at(x, z, h) in def[3] or _w.lake_at(x, z) >= 0 or _w.river_at(x, z).x < 40.0:
				continue
			if type == "shipwreck":
				if h < 0.2 or h > 1.6 or Vector2(x, z).distance_to(Vector2(_w.settlement.x, _w.settlement.z)) < 300.0:
					continue
			elif type == "cave_sea":
				if h < 1.4 or h > 3.1 or _w.height_at(x, z + 70.0) > 0.0:
					continue
			elif type == "swamp_hut":
				if h < -0.5 or h > 0.9:
					continue
			elif type == "hamlet":
				# Close to the sea, but on dry level ground.
				if h < 3.2 or h > 12.0 or _w.height_at(x, z + 190.0) > 0.0 or _spread(x, z, 26.0) > 2.6:
					continue
			elif type == "lighthouse":
				if h < 5.0 or h > 40.0 or _w.height_at(x, z + 110.0) > -0.5:
					continue
			elif type == "landing":
				if h < 1.0 or _lake_side(x, z, h) == Vector2.ZERO:
					continue
			elif h < 3.0:
				continue
			if Vector2(x - _w.settlement.x, z - _w.settlement.z).length() < 330.0:
				continue
			if _w.normal_at(x, z, 7.0).y < def[2] or not _far_enough(x, z, type, def[1]):
				continue
			if h > 45.0 and not _can_climb_to(x, z):
				continue
			var n := _rng.randi() % names.size()
			var rot := _rng.randf() * TAU
			if type == "landing":
				var to := _lake_side(x, z, h)
				rot = atan2(to.x, to.y)
			elif type.begins_with("cave") or type in ["hamlet", "mine"]:   # Entrances face downhill, hamlets face the sea.
				var fall := _w.normal_at(x, z, 14.0)
				rot = atan2(fall.x, fall.z) if type != "hamlet" else 0.0
			_w.pois.append({id = "%s_%d" % [type, placed], type = type, name = names[n], x = x, z = z, rot = rot})
			names.remove_at(n)
			placed += 1


## Direction to open lake water a few steps away, or zero. Used for the boat landings.
func _lake_side(x: float, z: float, h: float) -> Vector2:
	for i in 12:
		var d := Vector2.from_angle(i * TAU / 12.0)
		var near := _w.lake_at(x + d.x * 15.0, z + d.y * 15.0)
		if near < 0 or _w.lakes[near].frozen or _w.lake_at(x + d.x * 34.0, z + d.y * 34.0) != near or _w.lake_at(x + d.x * 60.0, z + d.y * 60.0) != near:
			continue
		if h - _w.lakes[near].level < 2.2 and _w.lakes[near].level - _w.height_at(x + d.x * 34.0, z + d.y * 34.0) > 0.7:
			return d
	return Vector2.ZERO


## True when a walker from the lowlands can climb to a point: keeps places off heights that are walled in by cliffs.
func _can_climb_to(x: float, z: float) -> bool:
	const CELL := 8.0
	const STEEP := 0.98
	var steps: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	var heights := {Vector2i.ZERO: _w.height_at(x, z)}
	var stack: Array[Vector2i] = [Vector2i.ZERO]
	while not stack.is_empty() and heights.size() < 16000:
		var c: Vector2i = stack.pop_back()
		var here: float = heights[c]
		if here < 40.0:
			return true
		var firm := _w.normal_at(x + c.x * CELL, z + c.y * CELL, CELL).y > 0.72
		var next: Array[Vector3] = []
		for s in steps:
			var q := c + s
			if heights.has(q):
				continue
			var at := Vector2(x + q.x * CELL, z + q.y * CELL)
			var h := _w.height_at(at.x, at.y)
			# The walker comes from q and goes up (or down) to c.
			if absf(here - h) > CELL * STEEP or (here > h and not firm) or _w.rim_at(at.x, at.y) > 0.0:
				continue
			heights[q] = h
			next.append(Vector3(q.x, h, q.y))
		# The lowest neighbour is tried first.
		next.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.y > b.y)
		for v in next:
			stack.append(Vector2i(int(v.x), int(v.z)))
	return false


## Height difference on a circle around a point.
func _spread(x: float, z: float, r: float) -> float:
	var lo := INF
	var hi := -INF
	for i in 8:
		var h := _w.height_at(x + cos(i * TAU / 8.0) * r, z + sin(i * TAU / 8.0) * r)
		lo = minf(lo, h)
		hi = maxf(hi, h)
	return hi - lo


func _far_enough(x: float, z: float, type: String, spacing: float) -> bool:
	for p in _w.pois:
		var need := spacing if p.type == type else 230.0
		if Vector2(p.x - x, p.z - z).length_squared() < need * need:
			return false
	return true
