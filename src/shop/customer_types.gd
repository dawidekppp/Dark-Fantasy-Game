class_name CustomerTypes
extends RefCounted
## Who comes shopping and what they look for. Edit data/shop/customers.json.
## wants: item id, item category, or "#food group" -> strength of the wish.

const FILE := "res://data/shop/customers.json"
const FIRST: Array[String] = ["Aldric", "Berta", "Corvin", "Dagna", "Edda", "Falk", "Gisa", "Hanno", "Ilse", "Jorun", "Kasimir", "Lene", "Marek", "Nela", "Osric", "Petra", "Radek", "Sunniva", "Tilda", "Ulf", "Vesna", "Wido", "Ysolde", "Zoran"]
const LAST: Array[String] = ["Ashdown", "Blackwater", "Crane", "Dunmore", "Eelmoor", "Fenner", "Greaves", "Hollis", "Ironwell", "Kettle", "Longstride", "Marsh", "Nightingale", "Oakes", "Pike", "Quarrel", "Reed", "Stonehand", "Tallow", "Underhill", "Vane", "Wick"]
const PLAIN := {title = "", share = 1.0, purse = 1.0, tolerance = 1.0, taste = 0.0, patience = 1.0, love = {}, rare = 0.0}
static var _all: Dictionary = {}
static var _tempers: Dictionary = {}


## What kind of person it is, on top of the trade: see data/shop/tempers.json. "love" multiplies the wants.
static func tempers() -> Dictionary:
	if _tempers.is_empty():
		_tempers = JSON.parse_string(FileAccess.get_file_as_string("res://data/shop/tempers.json"))
		for k: String in _tempers:
			_tempers[k].merge(PLAIN)
	return _tempers


static func temper(k: String) -> Dictionary:
	return tempers().get(k, PLAIN)


static func pick_temper(rng: RandomNumberGenerator) -> String:
	var total := 0.0
	for k: String in tempers():
		total += tempers()[k].share
	var t := rng.randf() * total
	for k: String in tempers():
		t -= tempers()[k].share
		if t <= 0.0:
			return k
	return "plain"


static func purse_of(type: String, temper_: String) -> Vector2:
	var p: Array = all()[type].purse
	return Vector2(p[0], p[1]) * float(temper(temper_).purse)


static func called(type: String, temper_: String) -> String:
	var a: String = temper(temper_).title
	var b: String = all()[type].title
	return b if a == "" else "%s %s" % [a, b.to_lower()]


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


static func desire(type: String, item: ItemDef, temper_ := "") -> float:
	var w: Dictionary = all()[type].wants
	var v := _best(w, item)
	var t := temper(temper_)
	if not t.love.is_empty():
		var love := _best(t.love, item)
		v = maxf(v, 0.6) * love if love > 0.0 else v * 0.55   # Somebody with a passion looks past the rest.
	return v * (1.0 + float(t.rare) * item.rarity)


static func _best(w: Dictionary, item: ItemDef) -> float:
	return maxf(maxf(w.get(String(item.id), 0.0), w.get("#" + String(item.food), 0.0)), w.get(String(item.category), 0.0))
