class_name Regions
extends RefCounted
## The kinds of land an expedition can go to. Numbers live in data/expeditions/regions.json: add an entry there to add a region.
## sea = how far from the middle the shore lies (share of the radius), lift/relief/scarp/vale/peaks/wall shape the ground,
## places = kind -> [least, most], heart = the one great place at the far end, deposits = [name, item, [from, to], pieces, models].

const PATH := "res://data/expeditions/regions.json"
const MORE := "res://data/expeditions/more_regions.json"   ## Further regions, same shape.
const EXTRA := "res://data/expeditions/lands.json"         ## What the regions got on top: ranges, gorges, new places, deposits, rare finds.
const DEPTHS: Array[String] = ["The outskirts", "The deep country", "The heart"]
const DEPTH_TEXT: Array[String] = ["Close to the road. Fewer beasts, modest finds.", "Hours from anybody. More beasts, better finds.", "Where nobody goes. The best there is, and what guards it."]
const DANGER: Array[String] = ["", "Mild", "Risky", "Dangerous", "Deadly", "Hopeless", "Hopeless"]

static var _all: Dictionary = {}


static func all() -> Dictionary:
	if _all.is_empty():
		var list: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		list.merge(JSON.parse_string(FileAccess.get_file_as_string(MORE)))
		var extra: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(EXTRA))
		for k: String in extra:
			for key: String in extra[k]:
				var v: Variant = extra[k][key]
				if v is Dictionary and list[k].has(key):
					list[k][key].merge(v, true)
				elif v is Array and list[k].has(key):
					list[k][key].append_array(v)
				else:
					list[k][key] = v
		_all = list
	return _all


static func of(kind: String) -> Dictionary:
	return all()[kind]


static func radius(tier: int) -> float:
	return 1200.0 + 230.0 * tier


## Order in the expedition window: the easiest first.
static func kinds() -> Array:
	var out := all().keys()
	var place := {}
	for i in out.size():
		place[out[i]] = int(all()[out[i]].trips) * 100 + int(all()[out[i]].danger) * 10 + i
	out.sort_custom(func(a: String, b: String) -> bool: return place[a] < place[b])
	return out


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
