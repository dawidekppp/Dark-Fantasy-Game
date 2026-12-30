class_name CustomerTypes
extends RefCounted
## Who comes shopping and what they look for. Edit data/shop/customers.json.
## wants: item id, item category, or "#food group" -> strength of the wish.

const FILE := "res://data/shop/customers.json"
const FIRST: Array[String] = ["Aldric", "Berta", "Corvin", "Dagna", "Edda", "Falk", "Gisa", "Hanno", "Ilse", "Jorun", "Kasimir", "Lene", "Marek", "Nela", "Osric", "Petra", "Radek", "Sunniva", "Tilda", "Ulf", "Vesna", "Wido", "Ysolde", "Zoran"]
const LAST: Array[String] = ["Ashdown", "Blackwater", "Crane", "Dunmore", "Eelmoor", "Fenner", "Greaves", "Hollis", "Ironwell", "Kettle", "Longstride", "Marsh", "Nightingale", "Oakes", "Pike", "Quarrel", "Reed", "Stonehand", "Tallow", "Underhill", "Vane", "Wick"]
static var _all: Dictionary = {}


static func all() -> Dictionary:
	if _all.is_empty():
		_all = JSON.parse_string(FileAccess.get_file_as_string(FILE))
	return _all


static func pick(rng: RandomNumberGenerator, rank: int) -> String:
	var total := 0.0
	for k: String in all():
		if all()[k].rank <= rank:
			total += all()[k].share
	var t := rng.randf() * total
	for k: String in all():
		if all()[k].rank <= rank:
			t -= all()[k].share
			if t <= 0.0:
				return k
	return "villager"


static func random_name(rng: RandomNumberGenerator) -> String:
	return "%s %s" % [FIRST[rng.randi() % FIRST.size()], LAST[rng.randi() % LAST.size()]]


static func desire(type: String, item: ItemDef) -> float:
	var w: Dictionary = all()[type].wants
	return maxf(maxf(w.get(String(item.id), 0.0), w.get("#" + String(item.food), 0.0)), w.get(String(item.category), 0.0))
