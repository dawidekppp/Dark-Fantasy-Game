class_name WorksData
extends RefCounted
## Loads what the workplaces are, what they make and which trades exist. Dishes and potions come from the cooking
## and alchemy data, so a new recipe is available to hired hands without another entry here.

const DIR := "res://data/production/"
const DAY_SECONDS := 1440.0        ## One game day in seconds of play.

static var _works := {}
static var _trades := {}
static var _crafts: Dictionary[String, CraftDef] = {}   ## "works/id"


static func works() -> Dictionary:
	if _works.is_empty():
		_works = _read("works")
	return _works


static func trades() -> Dictionary:
	if _trades.is_empty():
		_trades = _read("trades")
	return _trades


static func _read(file: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(DIR + file + ".json"))


static func crafts() -> Dictionary[String, CraftDef]:
	if not _crafts.is_empty():
		return _crafts
	var list := _read("crafts")
	for k: String in list:
		var d: Dictionary = list[k]
		var c := _craft(k.get_slice(":", 1) if k.contains(":") else k, d.works, int(d.makes), d.work, int(d.get("level", 1)), d.hint)
		for ids: String in d["in"]:
			c.parts.append(CraftDef.part(ids, int(d["in"][ids])))
	var crops := _read("crops")
	for k: String in crops:
		var d: Dictionary = crops[k]
		var c := _craft(k, d.where, int(d["yield"]), d.days, int(d.get("level", 1)), "One piece seeds a bed.")
		c.parts.append(CraftDef.part(k, 1))
		c.model = StringName(d.get("model", ""))
	for r in Recipes.all().values():
		var c := _craft(String(r.id), "kitchen", r.makes, r.time * 1.3 + 18.0, 1, r.hint)
		c.parts.assign(r.need)
	for p in Alchemy.potions().values():
		var c := _craft(String(p.id), "alchemy", p.makes, p.time * 1.2 + 16.0, 1, p.hint)
		for ids: StringName in p.usual:
			c.parts.append(CraftDef.part(String(ids), int(p.usual[ids])))
		if p.base != &"water":
			c.parts.append(CraftDef.part(String(p.base), 1))
	return _crafts


static func _craft(k: String, where: String, makes: int, work: float, level: int, hint: String) -> CraftDef:
	var c := CraftDef.new()
	c.id = StringName(k)
	c.works = where
	c.makes = makes
	c.work = work
	c.level = level
	c.hint = hint
	_crafts[where + "/" + k] = c
	return c


static func craft(works_id: String, id: StringName) -> CraftDef:
	return crafts().get(works_id + "/" + String(id))


static func crafts_of(works_id: String) -> Array[CraftDef]:
	var out: Array[CraftDef] = []
	for c in crafts().values():
		if c.works == works_id:
			out.append(c)
	return out
