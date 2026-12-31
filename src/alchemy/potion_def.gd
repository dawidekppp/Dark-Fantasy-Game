class_name PotionDef
extends RefCounted
## One mixture: the base it needs, the direction and strength of its essence, and the heat it wants.

var id: StringName                 ## Also the item it makes.
var base: StringName = &"water"
var aim := Vector3.ZERO            ## x life(+) venom(-), y ember(+) frost(-), z stone(+) dream(-).
var power := 0.0
var band := Vector2(0.3, 0.6)      ## Right temperature, 0..1.
var time := 30.0                   ## Seconds inside the band.
var makes := 2
var mash := {}                     ## Fermented instead of extracted: exact ingredients.
var known := false
var usual := {}                    ## The mixture everybody uses, also the hired alchemist.
var hint := ""


static func from_dict(key: String, d: Dictionary) -> PotionDef:
	var p := PotionDef.new()
	p.id = StringName(key)
	p.base = StringName(d.base)
	if d.has("aim"):
		p.aim = Vector3(d.aim[0], d.aim[1], d.aim[2]).normalized()
	p.power = d.power
	p.band = Vector2(d.band[0], d.band[1])
	p.time = d.time
	p.makes = int(d.makes)
	p.mash = d.get("mash", {})
	p.known = d.get("known", false)
	for k: String in d.usual:
		p.usual[StringName(k)] = int(d.usual[k])
	p.hint = d.hint
	return p


func title() -> String:
	return Items.of(id).title
