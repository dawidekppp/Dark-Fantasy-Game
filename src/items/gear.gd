class_name Gear
extends RefCounted
## What the things in the pack do in a fight. The best blade and the best cover count by themselves, nothing has to be worn.
## Numbers live in data/items/gear.json: `strike` multiplies the player's blows, `cover` is the share of a blow that comes through.

const FILE := "res://data/items/gear.json"
static var _all := {}


static func all() -> Dictionary:
	if _all.is_empty():
		_all = JSON.parse_string(FileAccess.get_file_as_string(FILE))
	return _all


## The strongest strike and the best covers in a list of stacks. Two different covers (a shield and a coat) add up.
static func best(stacks: Array[ItemStack]) -> Vector2:
	var strike := 1.0
	var shield := 1.0
	var coat := 1.0
	for s in stacks:
		var g: Dictionary = all().get(String(s.id), {})
		if g.is_empty():
			continue
		var fine := lerpf(0.85, 1.15, s.quality)
		strike = maxf(strike, 1.0 + (float(g.get("strike", 1.0)) - 1.0) * fine)
		var c := 1.0 - (1.0 - float(g.get("cover", 1.0))) * fine
		if g.get("held", false):
			shield = minf(shield, c)
		else:
			coat = minf(coat, c)
	return Vector2(strike, shield * coat)


static func note(id: StringName) -> String:
	var g: Dictionary = all().get(String(id), {})
	var out: Array[String] = []
	if g.has("strike"):
		out.append("In the pack: your blows hit %d%% harder" % roundi((float(g.strike) - 1.0) * 100.0))
	if g.has("cover"):
		out.append("In the pack: takes %d%% off every blow" % roundi((1.0 - float(g.cover)) * 100.0))
	return ". ".join(out)
