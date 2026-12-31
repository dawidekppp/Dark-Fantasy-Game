class_name Wonders
extends RefCounted
## Rare places that no map promises. Decided by the seed of the expedition; most trips have none or one.

## type -> chance at depth 1, more per depth, regions that suit it (chance doubled), regions that never have it.
const LIST := {
	motherlode = [0.16, 0.05, ["mountain", "wasteland", "peaks"], []],
	moonwell = [0.09, 0.03, ["ancient", "dark", "frozen", "peaks"], ["coast"]],
	bloom = [0.12, 0.02, ["plains", "temperate", "jungle", "ancient"], ["wasteland"]],
	steam_vents = [0.10, 0.02, ["mountain", "wasteland", "frozen", "peaks"], ["coast", "plains", "swamp"]],
	crater = [0.015, 0.02, ["wasteland", "peaks", "plains"], []],
}
const ORES: Array[String] = ["silver_ore", "gold_nugget", "copper_ore", "iron_ore", "bloodstone", "obsidian", "amber", "coal", "quartz", "frost_crystal"]
const FLOWERS := {jungle = "ghost_orchid", peaks = "snow_lotus", frozen = "frostmint", plains = "sunthread", ancient = "moonpetal", dark = "nightbell", swamp = "nightbell"}


## What grows, lies or glitters there. Loot lays it out like a rich spot.
static func goods(type: String, place: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	var tier := int(place.tier)
	match type:
		"motherlode":
			var here: Array = Regions.of(place.kind).deposits.map(func(d: Array) -> String: return d[1]).filter(func(id: String) -> bool: return id in ORES)
			here.sort_custom(func(a: String, b: String) -> bool: return Items.of(StringName(a)).value > Items.of(StringName(b)).value)
			return {item = here[0] if not here.is_empty() else ["silver_ore", "gold_nugget", "copper_ore"][rng.randi() % 3], pieces = [2, 4], amount = 9 + tier * 2}
		"bloom":
			return {item = FLOWERS.get(place.kind, "moonpetal"), pieces = [1, 2], amount = 7 + tier * 2}
		"moonwell":
			return {item = "moonpetal", pieces = [1, 1], amount = 3 + tier}
		"steam_vents":
			return {item = "obsidian", pieces = [1, 3], amount = 5 + tier}
		"crater":
			return {item = "star_iron", pieces = [1, 1], amount = 1 + tier}
	return {}


static func chosen(place: Dictionary) -> Array[String]:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([int(place.seed), "wonders"])
	var out: Array[String] = []
	for type: String in LIST:
		var d: Array = LIST[type]
		var c := float(d[0]) + float(d[1]) * (int(place.tier) - 1)
		if place.kind in d[2]:
			c *= 2.0
		if rng.randf() < c and not place.kind in d[3]:
			out.append(type)
	return out
