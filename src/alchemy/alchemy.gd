class_name Alchemy
extends RefCounted
## The rules of the alchemist's tower. Cooking asks for a list of ingredients; alchemy asks for a direction:
## every reagent pulls the flask towards life or venom, ember or frost, stone or dream, and a potion forms when the
## sum points the right way, is strong enough, sits in the right base and keeps the right heat for long enough.

const PATH := "res://data/alchemy/"
const BASES: Array[StringName] = [&"water", &"spirit", &"tallow"]
const MATCH := 0.90                ## Cosine between flask and potion from which the mixture turns.
const RAW := 0.45                  ## What an unground reagent gives away.
const AXES := [["Life", "Venom"], ["Ember", "Frost"], ["Stone", "Dream"]]

static var _potions: Dictionary[StringName, PotionDef] = {}
static var _reagents: Dictionary[StringName, Vector3] = {}


static func potions() -> Dictionary[StringName, PotionDef]:
	if _potions.is_empty():
		var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(PATH + "potions.json"))
		for k: String in d:
			_potions[StringName(k)] = PotionDef.from_dict(k, d[k])
	return _potions


static func reagents() -> Dictionary[StringName, Vector3]:
	if _reagents.is_empty():
		var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(PATH + "reagents.json"))
		for k: String in d:
			_reagents[StringName(k)] = Vector3(d[k][0], d[k][1], d[k][2])
	return _reagents


static func is_reagent(id: StringName) -> bool:
	return reagents().has(id) or id == &"grain"


## How much of its essence a piece gives: badly ground still beats whole.
static func strength(s: ItemStack) -> float:
	return 0.6 + 0.4 * s.prep_quality if s.prep == &"grind" else RAW


## The potion a flask with this content is on the way to, or null.
static func find(base: StringName, essence: Vector3, solids: Dictionary) -> PotionDef:
	var best: PotionDef = null
	var closest := MATCH
	for p in potions().values():
		if p.base != base:
			continue
		if not p.mash.is_empty():
			if solids.size() == p.mash.size() and p.mash.keys().all(func(k: String) -> bool: return solids.get(StringName(k), 0) >= int(p.mash[k])):
				return p
			continue
		if solids.has(&"grain") or essence.length() < p.power:
			continue
		var c := essence.normalized().dot(p.aim)
		if c > closest:
			closest = c
			best = p
	return best


## Words for an essence, strongest pull first.
static func describe(v: Vector3) -> String:
	var parts := []
	for i in 3:
		if absf(v[i]) > 0.25:
			parts.append([absf(v[i]), AXES[i][0 if v[i] > 0.0 else 1].to_lower()])
	parts.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	if parts.is_empty():
		return "almost nothing"
	return ", ".join(parts.map(func(p: Array) -> String: return ("strong " if p[0] > 2.0 else ("faint " if p[0] < 0.7 else "")) + p[1]))
