class_name ExpeditionBook
extends RefCounted
## What the player has seen of the world beyond the property: trips made, how deep into each region, best haul.
## Also decides which lands are open and which map waits next.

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
	return {trips = trips, falls = falls, regions = regions.duplicate(true)}


func from_dict(d: Dictionary) -> void:
	trips = int(d.get("trips", 0))
	falls = int(d.get("falls", 0))
	for k: String in d.get("regions", {}):
		if Regions.all().has(k):
			var r: Dictionary = d.regions[k]
			regions[k] = {visits = int(r.visits), depth = int(r.depth), best = int(r.best), last = str(r.last)}
