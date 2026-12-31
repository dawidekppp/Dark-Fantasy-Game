class_name ExpeditionBook
extends RefCounted
## What the player has seen of the world beyond the property: trips made, how deep into each region, best haul.
## Also decides which lands are open and which map waits next.

## What can be paid for before leaving. The price grows with the danger of the land, see provision_cost().
const PROVISIONS := {
	guide = {title = "Local guide", rate = 18, text = "Knows three things that are on no map, and marks them on yours."},
	wagon = {title = "Second wagon", rate = 14, text = "140 more litres for the way home."},
	tracker = {title = "Tracker", rate = 22, text = "Reads the signs before you arrive: whether something huge lives there, and where."},
	healer = {title = "Healer at the camp", rate = 26, text = "If you fall, you are carried back whole, and nothing you carry is lost."},
}

var provisions: Array[String] = []                ## What was ordered last time, offered again.
var trips := 0                                    ## Expeditions the player walked home from.
var falls := 0
var regions: Dictionary[String, Dictionary] = {}  ## kind -> {visits, depth, best, last}


func record(kind: String) -> Dictionary:
	return regions.get(kind, {visits = 0, depth = 0, best = 0, last = ""})


## Empty when the region is open, otherwise what is still missing.
func locked(kind: String) -> String:
	var need := int(Regions.of(kind).trips)
	if trips >= need:
		return ""
	return "Known after %d safe return%s. You have %d." % [need, "" if need == 1 else "s", trips]


## Deepest part of the region the player may head for, 1 to 3.
func depth(kind: String) -> int:
	return clampi(int(record(kind).depth) + 1, 1, 3)


## The same land waits until the player has been there; every visit leads to new ground.
func offer(kind: String, tier: int, world_seed: int) -> Dictionary:
	var def := Regions.of(kind)
	var s := hash([world_seed, kind, tier, int(record(kind).visits)]) & 0x3fffffff
	var names: Array = def.names
	return {kind = kind, tier = tier, seed = s, hours = float(def.hours) + 1.0 * (tier - 1), name = names[s % names.size()]}


static func cost(kind: String, tier: int) -> int:
	return int(Regions.of(kind).cost) * tier + (12 * (tier - 1))


static func provision_cost(id: String, danger: int) -> int:
	return int(PROVISIONS[id].rate) * danger * danger


func left_for(place: Dictionary) -> void:
	var r := record(place.kind)
	r.visits = int(r.visits) + 1
	r.last = place.name
	regions[place.kind] = r


func came_back(place: Dictionary, value: int, fell: bool) -> void:
	if fell:
		falls += 1
		return
	trips += 1
	var r := record(place.kind)
	r.depth = maxi(int(r.depth), int(place.tier))
	r.best = maxi(int(r.best), value)
	regions[place.kind] = r


func to_dict() -> Dictionary:
	return {provisions = provisions, trips = trips, falls = falls, regions = regions.duplicate(true)}


func from_dict(d: Dictionary) -> void:
	trips = int(d.get("trips", 0))
	falls = int(d.get("falls", 0))
	provisions.assign(d.get("provisions", []).filter(func(k: Variant) -> bool: return PROVISIONS.has(k)))
	for k: String in d.get("regions", {}):
		if Regions.all().has(k):
			var r: Dictionary = d.regions[k]
			regions[k] = {visits = int(r.visits), depth = int(r.depth), best = int(r.best), last = str(r.last)}
