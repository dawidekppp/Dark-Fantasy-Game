class_name CraftDef
extends RefCounted
## One thing a workplace can make, in the same form for planks, dishes, potions and field crops.
## Parts look like recipe parts: {any: [item ids or "#food group"], n}.

var id: StringName                 ## Also the item it makes.
var works := ""
var makes := 1
var work := 30.0                   ## Seconds of steady work by an average hand. For crops: days in the ground.
var parts: Array[Dictionary] = []
var level := 1                     ## Level of the workplace that allows it.
var hint := ""
var model: StringName = &""        ## Crops only: what stands in the bed.


func title() -> String:
	return Items.of(id).title


func parts_text() -> String:
	return ", ".join(parts.map(RecipeDef.part_text))


static func part(ids: String, n: int) -> Dictionary:
	return {any = Array(ids.split("|")), n = n}
