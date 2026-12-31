class_name Conditions
extends RefCounted
## What makes two trips into the same region different: the shape of the ground and what goes on there.
## Decided by the seed of the place. Data: data/expeditions/conditions.json.

const PATH := "res://data/expeditions/conditions.json"
const GREEN: Array[StringName] = [&"mushroom", &"herb", &"berry"]

static var _all: Dictionary = {}


static func all() -> Dictionary:
	if _all.is_empty():
		_all = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	return _all


static func land_of(place: Dictionary) -> Dictionary:
	return _pick(all().lands, int(place.seed), "land")


static func event_of(place: Dictionary) -> Dictionary:
	return _pick(all().events, int(place.seed), "event")


static func _pick(from: Dictionary, s: int, salt: String) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([s, salt])
	var total := 0.0
	for k: String in from:
		total += from[k].share
	var t := rng.randf() * total
	for k: String in from:
		t -= from[k].share
		if t <= 0.0:
			return from[k].merged({id = k})
	return from.values()[0]


## The region with the ground of this very place worked in.
static func shaped(place: Dictionary) -> Dictionary:
	var def: Dictionary = Regions.of(place.kind).duplicate()
	var l := land_of(place)
	for k: String in ["relief", "scarp", "vale", "lift", "range", "gorge"]:
		def[k] = float(def.get(k, 0.0)) * float(l.get(k, 1.0))
	if float(def.lakes[1]) > 0:   # Marsh and dry land have none to begin with.
		def.lakes = [maxi(int(def.lakes[0]) + int(l.lakes), 0), maxi(int(def.lakes[1]) + int(l.lakes), 0)]
	return def


## How many pieces a rich spot holds here, compared with a normal trip.
static func gather(event: Dictionary, item: StringName) -> float:
	var f := float(event.get("gather", 1.0))
	if Items.has(item) and Items.of(item).food in GREEN:
		f *= float(event.get("green", 1.0))
	return f
