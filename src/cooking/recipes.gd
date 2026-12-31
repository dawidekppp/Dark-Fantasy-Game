class_name Recipes
extends RefCounted
## Recipe database and the rules that turn a pot full of things into a dish of some quality.

const FILE := "res://data/cooking/recipes.json"
static var _all: Dictionary[StringName, RecipeDef] = {}


static func all() -> Dictionary[StringName, RecipeDef]:
	if _all.is_empty():
		var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(FILE))
		for k: String in d:
			_all[StringName(k)] = RecipeDef.from_dict(k, d[k])
	return _all


static func of(id: StringName) -> RecipeDef:
	return all().get(id)


static func for_vessel(v: StringName) -> Array[RecipeDef]:
	var out: Array[RecipeDef] = []
	for r in all().values():
		if r.vessel == v or String(v) in r.also:
			out.append(r)
	return out


## Whether a recipe for this vessel asks for the item by name, like bones in a soup or frost crystal in a custard.
static func names(vessel: StringName, id: StringName) -> bool:
	for r in for_vessel(vessel):
		for p: Dictionary in r.need + r.extra:
			if String(id) in p.any:
				return true
	return false


## The most demanding recipe whose needs are all met, or null.
static func find(vessel: StringName, contents: Array[ItemStack]) -> RecipeDef:
	var best: RecipeDef = null
	var best_score := -INF
	for r in for_vessel(vessel):
		var m := r.match_contents(contents)
		if m.ok:
			var score: float = -4.0 * float(m.strays) + m.extras.count(true)
			for p in r.need:
				score += p.n * (1.0 if RecipeDef._width(p) >= 10 else 1.6)
			if score > best_score:
				best_score = score
				best = r
	return best


## How well a cooking time fits. t = 1 is just done.
static func timing(t: float) -> float:
	if t < 1.0:
		return smoothstep(0.45, 1.0, t)
	return 1.0 - smoothstep(1.35, 2.2, t)


## Final dish. care: 0..1 for stirring or turning. Returns {stack, recipe, notes}.
static func finish(vessel: StringName, contents: Array[ItemStack], t: float, care: float, heat := -1.0) -> Dictionary:
	var notes := PackedStringArray()
	var r := find(vessel, contents)
	var food := 0
	var q := 0.0
	var f := 0.0
	for s in contents:
		if s.def().food != &"" and s.def().food != &"water":
			food += s.count
			q += s.quality * s.count
			f += s.freshness_factor() * s.count
	if food == 0:
		return {stack = null, recipe = null, notes = PackedStringArray(["Nothing edible in there."])}
	q /= food
	f /= food
	if t >= 2.2:
		return {stack = ItemStack.make(&"burnt_food", maxi(food / 2, 1), 0.0), recipe = null, notes = PackedStringArray(["Burnt to charcoal."])}
	var time_score := timing(t)
	if r == null:
		if vessel == &"bowl":
			return {stack = null, recipe = null, notes = PackedStringArray(["This does not come together. Try flour with water, or with butter and egg."])}
		notes.append("No proper dish, but it fills a belly.")
		return {stack = ItemStack.make(&"pottage", clampi(food / 2, 1, 4), clampf(q * f * 0.6 * lerpf(0.3, 1.0, time_score), 0.0, 0.55)), recipe = null, notes = notes}
	var m := r.match_contents(contents)
	var score: float = q * 0.34 + f * 0.14 + m.prep * 0.16 + time_score * 0.24 + care * 0.12
	for i in r.extra.size():
		if m.extras[i]:
			score += r.extra[i].bonus * 0.9
	if heat >= 0.0 and r.time > 0.0:   # A fire a good way off costs a little. Sleeping embers or a blaze cost more.
		var off := maxf(absf(heat - r.heat) - 0.2, 0.0)
		score -= minf(off * 0.45, 0.14)
		if off > 0.08:
			notes.append("The fire was too fierce for this." if heat > r.heat else "It wanted a stronger fire.")
	score -= minf(float(m.strays) * 0.07, 0.4)
	if time_score < 0.35:
		score = minf(score, 0.19)
	if f < 0.4:
		score = minf(score, 0.19)
		notes.append("Some of it had spoiled.")
	if m.prep < 0.35:
		notes.append("Chopped ingredients would have cooked more evenly.")
	if time_score < 0.6:
		notes.append("Taken off too early." if t < 1.0 else "Left on too long.")
	if care < 0.5:
		notes.append("Turn it halfway next time." if r.turn else ("Overworked." if vessel == &"bowl" else "It caught at the bottom. Stir more often."))
	if m.strays > 0:
		notes.append("Something in it did not belong.")
	var stack := ItemStack.make(r.id, r.makes, clampf(score, 0.02, 1.0))
	return {stack = stack, recipe = r, notes = notes}
