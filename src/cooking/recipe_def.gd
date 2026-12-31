class_name RecipeDef
extends RefCounted
## One dish: where it is made, what it needs, what improves it. Loaded from data/cooking/recipes.json by Recipes.

const VESSEL_NAMES := {bowl = "Mixing bowl", pot = "Cooking pot", pan = "Frying pan", oven = "Bread oven", grill = "Fire grate"}
const GOOD_HEAT := {pot = 0.55, pan = 0.7, oven = 0.6, grill = 0.75, bowl = 0.0}   ## Unless the recipe says otherwise.

var id: StringName                 ## Also the id of the item it makes.
var title := ""
var vessel: StringName
var also: Array = []               ## Other vessels it can be made in.
var heat := 0.6                    ## How strong the fire should be, 0..1.
var makes := 1
var time := 0.0                    ## Seconds over a good fire.
var stir := false
var turn := false                  ## Has to be turned once, halfway.
var need: Array[Dictionary] = []   ## {any: ids or "#food group", n, prep?}
var extra: Array[Dictionary] = []  ## Same, plus bonus.
var known := false
var hint := ""


static func from_dict(key: String, d: Dictionary) -> RecipeDef:
	var r := RecipeDef.new()
	r.id = StringName(key)
	r.title = d.title
	r.vessel = StringName(d.vessel)
	r.also = d.get("also", [])
	r.heat = d.get("heat", GOOD_HEAT[d.vessel])
	r.makes = int(d.makes)
	r.time = d.get("time", 0.0)
	r.stir = d.get("stir", false)
	r.turn = d.get("turn", false)
	r.need.assign(d.need)
	r.extra.assign(d.get("extra", []))
	r.known = d.get("known", false)
	r.hint = d.hint
	return r


static func fits(part: Dictionary, item: StringName) -> bool:
	for a: String in part.any:
		if a == String(item) or (a.begins_with("#") and Items.of(item).food == StringName(a.substr(1))):
			return true
	return false


static func part_text(part: Dictionary) -> String:
	var names := PackedStringArray()
	for a: String in part.any:
		names.append("any " + a.substr(1) if a.begins_with("#") else Items.of(StringName(a)).title.to_lower())
	return "%d x %s%s" % [int(part.n), " or ".join(names), ", chopped" if part.get("prep", "") == "chop" else ""]


## Assigns the contents to the parts of this recipe. {ok, met: pieces per need, extras: extras used, prep, strays}
func match_contents(contents: Array[ItemStack]) -> Dictionary:
	var left := {}
	for s in contents:
		left[s] = s.count
	var out := {ok = true, met = [], extras = [], prep = 0.0, strays = 0}
	var prep_sum := 0.0
	var prep_n := 0
	# Narrow parts first, so "any herb" never takes the frostmint another part asks for.
	var order := range(need.size())
	order.sort_custom(func(a: int, b: int) -> bool: return _width(need[a]) < _width(need[b]))
	out.met.resize(need.size())
	for i: int in order:
		var want := int(need[i].n)
		var got := 0
		for s in contents:
			if got < want and left[s] > 0 and fits(need[i], s.id):
				var k := mini(want - got, left[s])
				left[s] -= k
				got += k
				if need[i].has("prep"):
					prep_sum += k * (s.prep_quality if String(s.prep) == need[i].prep else 0.0)
					prep_n += k
		out.met[i] = got
		if got < want:
			out.ok = false
	for e in extra:
		var got := 0
		for s in contents:
			if got < int(e.n) and left[s] > 0 and fits(e, s.id):
				left[s] -= 1
				got += 1
				if e.has("prep"):
					prep_sum += s.prep_quality if String(s.prep) == e.prep else 0.15
					prep_n += 1
		out.extras.append(got >= int(e.n))
	for s: ItemStack in left:   # A second helping of something the dish already uses is fine.
		var welcome := need.any(func(p: Dictionary) -> bool: return fits(p, s.id)) or extra.any(func(p: Dictionary) -> bool: return fits(p, s.id))
		out.strays += left[s] if not welcome else maxi(left[s] - 1, 0) * 0.5
	out.prep = prep_sum / prep_n if prep_n > 0 else 1.0
	return out


static func _width(p: Dictionary) -> int:
	var w := 0
	for a: String in p.any:
		w += 10 if a.begins_with("#") else 1
	return w
