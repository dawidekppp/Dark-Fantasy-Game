class_name GardenBed
extends RefCounted
## One bed of soil: what grows in it, how far it is, and how wet it is. No nodes.

const DRY_AFTER := 0.8             ## Days until a watered bed is dry.

var crop: StringName = &""
var t := 0.0                       ## 0 sown, 1 ripe.
var water := 0.0
var thirst := 0.0                  ## Days spent dry while growing.
var seed_quality := 0.4


func sow(id: StringName, quality: float) -> void:
	crop = id
	t = 0.0
	thirst = 0.0
	water = maxf(water, 0.25)
	seed_quality = quality


func is_ripe() -> bool:
	return crop != &"" and t >= 1.0


func is_dry() -> bool:
	return crop != &"" and t < 1.0 and water < 0.3


func advance(days: float, grow_days: float, rain: bool) -> void:
	if rain:
		water = 1.0
	if crop == &"" or t >= 1.0:
		water = maxf(water - days / DRY_AFTER, 0.0)
		return
	var wet := minf(days, water * DRY_AFTER)
	water = maxf(water - days / DRY_AFTER, 0.0)
	thirst += days - wet
	t = minf(t + (wet + (days - wet) * 0.2) / grow_days, 1.0)   # Dry beds hardly grow.


## Clears the bed. `extra` pieces come from better soil, `skill` from the hands that did it.
func harvest(craft: CraftDef, extra: int, skill: float) -> ItemStack:
	var care := 1.0 - clampf(thirst / maxf(craft.work, 0.5), 0.0, 1.0)
	var n := maxi(roundi(craft.makes * lerpf(0.5, 1.0, care)) + extra, 1)
	var s := ItemStack.make(crop, n, clampf(0.12 + seed_quality * 0.3 + care * 0.25 + skill * 0.25, 0.05, 0.95))
	crop = &""
	t = 0.0
	return s


func to_dict() -> Dictionary:
	return {crop = String(crop), t = t, water = water, thirst = thirst, q = seed_quality}


func from_dict(d: Dictionary) -> void:
	crop = StringName(d.get("crop", ""))
	if crop != &"" and not Items.has(crop):
		crop = &""
	t = d.get("t", 0.0)
	water = d.get("water", 0.0)
	thirst = d.get("thirst", 0.0)
	seed_quality = d.get("q", 0.4)
