class_name WildPlaces
extends RefCounted
## The kinds of places added for the expedition lands: names, how level the ground has to be, clearing and pad.
## What stands there is in WildLayouts, what lies there in data/expeditions/place_loot.json, what happened there in Stories.

## type: [least normal.y over 7 m, names]
const KINDS := {
	barrow = [0.945, ["The Long Barrow", "King's Pillow", "Barrow of the Two Sisters", "The Green Door", "Hollow Hill"]],
	cavern = [0.92, ["The Undercroft", "The Dripping Halls", "Lanternless", "Old Mother's Belly", "The Deep Rooms"]],
	old_fort = [0.945, ["Fort Hallow", "The Broken Muster", "Ravensgard", "Last Garrison", "Thornwall Keep"]],
	broken_bridge = [0.90, ["The Severed Bridge", "Tollman's End", "The Bridge of One Bank", "Kingsfoot Span"]],
	lost_expedition = [0.95, ["Harl's Last Camp", "The Surveyors' Camp", "Company of the Lamp", "Camp of Forty", "The Botanist's Camp"]],
	hidden_glen = [0.945, ["The Quiet Glen", "Fawnrest", "The Unwalked Green"]],
	overgrown_shrine = [0.945, ["The Rooted Altar", "Shrine of the Green Mouth", "The Leaf God", "Vinehallow"]],
	ziggurat = [0.94, ["The Black Steps", "House of the Rain King", "The Serpent Stair", "Mouth of the Sun"]],
	cloister = [0.945, ["Cloister of the Ninth Hour", "The Silent Abbey", "St. Orren's", "The Unlit Chapter"]],
	sunken_ruin = [0.93, ["The Drowned Court", "Halls Below", "The Slow Palace"]],
	crater = [0.90, ["The Fallen Star"]],
	cache = [0.90, ["Something buried"]],
	moonwell = [0.93, ["The Moonwell"]],
	bloom = [0.93, ["The Great Bloom"]],
	motherlode = [0.90, ["The Mother Lode"]],
	steam_vents = [0.92, ["The Breathing Ground"]],
}
## Not on any map and never hinted at by the compass: found by walking, by a written clue, or by following something.
const SECRET: Array[String] = ["cache", "crater", "moonwell", "bloom", "motherlode", "steam_vents", "hidden_glen"]
const CLEARING := {barrow = 21.0, cavern = 23.0, old_fort = 30.0, broken_bridge = 24.0, lost_expedition = 15.0, hidden_glen = 27.0, overgrown_shrine = 15.0, ziggurat = 30.0, cloister = 30.0, sunken_ruin = 24.0,
	crater = 24.0, cache = 5.0, moonwell = 17.0, bloom = 24.0, motherlode = 12.0, steam_vents = 18.0}
const PADS := {barrow = Vector2(17, 15), cavern = Vector2(17, 17), old_fort = Vector2(23, 18), broken_bridge = Vector2(21, 14), lost_expedition = Vector2(9, 9), hidden_glen = Vector2(10, 16), overgrown_shrine = Vector2(8, 10),
	ziggurat = Vector2(20, 16), cloister = Vector2(23, 18), sunken_ruin = Vector2(12, 18), crater = Vector2(2, 14), moonwell = Vector2(9, 10), bloom = Vector2(6, 14), motherlode = Vector2(4, 8), steam_vents = Vector2(9, 11)}


## In the shape of PoiPlacer.TYPES, together with the older kinds.
static func types() -> Dictionary:
	var out := PoiPlacer.TYPES.duplicate()
	for k: String in KINDS:
		out[k] = [1, 500.0, KINDS[k][0], [], KINDS[k][1]]
	return out


static func clearing(type: String) -> float:
	return PoiPlacer.CLEARING.get(type, CLEARING.get(type, 9.0))
