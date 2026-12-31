class_name Regions
extends RefCounted
## The kinds of land an expedition can go to. Numbers live in data/expeditions/regions.json: add an entry there to add a region.
## sea = how far from the middle the shore lies (share of the radius), lift/relief/scarp/vale/peaks/wall shape the ground,
## places = kind -> [least, most], heart = the one great place at the far end, deposits = [name, item, [from, to], pieces, models].

const PATH := "res://data/expeditions/regions.json"
const DEPTHS: Array[String] = ["The outskirts", "The deep country", "The heart"]
const DEPTH_TEXT: Array[String] = ["Close to the road. Fewer beasts, modest finds.", "Hours from anybody. More beasts, better finds.", "Where nobody goes. The best there is, and what guards it."]
const DANGER: Array[String] = ["", "Mild", "Risky", "Dangerous", "Deadly", "Hopeless", "Hopeless"]

static var _all: Dictionary = {}


static func all() -> Dictionary:
	if _all.is_empty():
		_all = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	return _all


static func of(kind: String) -> Dictionary:
	return all()[kind]


static func radius(tier: int) -> float:
	return 900.0 + 200.0 * tier


## 1..6, region and depth together.
static func danger(kind: String, tier: int) -> int:
	return int(of(kind).danger) + tier - 1


## Animals and monsters that live there, most dangerous first.
static func beasts(kind: String) -> Array[SpeciesDef]:
	var out: Array[SpeciesDef] = []
	var land: Dictionary = of(kind).biomes
	for d: SpeciesDef in Species.all().values():
		if d.is_giant():   # Nobody can promise one of those.
			continue
		var w := 0.0
		for b: String in land:
			w += float(d.biomes.get(int(b), 0.0)) * float(land[b])
		if w > 1.5 and d.temper != SpeciesDef.Temper.BIRD or (kind == "coast" and d.biomes.has(WorldData.Biome.COAST)):
			out.append(d)
	out.sort_custom(func(a: SpeciesDef, b: SpeciesDef) -> bool: return a.damage > b.damage)
	return out
