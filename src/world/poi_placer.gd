class_name PoiPlacer
extends RefCounted
## Chooses the settlement site and scatters points of interest where the terrain suits them.

const B := WorldData.Biome
## type: [count, minimum spacing, max slope (normal.y), allowed biomes, name parts]
const TYPES := {
	ruin_tower = [5, 700.0, 0.93, [B.GRASSLAND, B.TEMPERATE, B.DARK, B.WASTELAND, B.FROZEN], ["Broken Watch", "Hollow Tower", "Raven's Keep", "The Last Beacon", "Gallows Spire", "Widow's Watch"]],
	ruin_arch = [6, 650.0, 0.92, [B.TEMPERATE, B.ANCIENT, B.DARK, B.WASTELAND, B.GRASSLAND], ["Fallen Gate", "Pilgrim's Arch", "Gate of Ash", "The Severed Wall", "Old Toll Gate", "Kingless Gate", "Moss Gate"]],
	stone_circle = [5, 800.0, 0.95, [B.ANCIENT, B.GRASSLAND, B.DARK, B.FROZEN, B.SWAMP], ["The Listening Stones", "Nine Sisters", "Hag's Ring", "Stones of the Drowned", "Winter Circle", "The Silent Court"]],
	ruin_cabin = [8, 500.0, 0.94, [B.TEMPERATE, B.DARK, B.ANCIENT, B.FROZEN, B.SWAMP], ["Trapper's Rest", "Abandoned Cabin", "Charburner's Hut", "The Empty Hearth", "Witchwood Cabin", "Rotting Lodge", "Hunter's Folly", "Last Shelter", "Collapsed Hut"]],
	camp = [8, 500.0, 0.95, [B.GRASSLAND, B.TEMPERATE, B.WASTELAND, B.FROZEN, B.DARK], ["Cold Camp", "Deserted Camp", "Pedlar's Camp", "Ashen Firepit", "Lost Expedition", "Prospector's Camp", "Lonely Camp", "Forsaken Camp", "Scout's Camp"]],
	shipwreck = [3, 900.0, 0.90, [B.COAST], ["Wreck of the Marrow", "The Drowned Maiden", "Wreck of the Pale Gull", "Broken Keel"]],
}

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
		for attempt in 2600:
			if placed >= def[0]:
				break
			var x := _rng.randf_range(-3700.0, 3700.0)
			var z := _rng.randf_range(-3700.0, 3400.0)
			if _w.rim_at(x, z) > -90.0:
				continue
			var h := _w.height_at(x, z)
			if not _w.biome_at(x, z, h) in def[3] or _w.lake_at(x, z) >= 0 or _w.river_at(x, z).x < 40.0:
				continue
			if type == "shipwreck":
				if h < 0.2 or h > 1.6 or Vector2(x, z).distance_to(Vector2(_w.settlement.x, _w.settlement.z)) < 300.0:
					continue
			elif h < 1.2:
				continue
			if _w.normal_at(x, z, 7.0).y < def[2] or not _far_enough(x, z, type, def[1]):
				continue
			var n := _rng.randi() % names.size()
			_w.pois.append({id = "%s_%d" % [type, placed], type = type, name = names[n], x = x, z = z, rot = _rng.randf() * TAU})
			names.remove_at(n)
			placed += 1


func _far_enough(x: float, z: float, type: String, spacing: float) -> bool:
	for p in _w.pois:
		var need := spacing if p.type == type else 260.0
		if Vector2(p.x - x, p.z - z).length_squared() < need * need:
			return false
	return true
