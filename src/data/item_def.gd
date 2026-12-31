class_name ItemDef
extends RefCounted
## Facts about one kind of item. Loaded from data/items/items.json by Items.

const RARITY_NAMES: Array[String] = ["Common", "Uncommon", "Rare", "Very rare", "Epic", "Legendary"]
const RARITY_COLORS: Array[Color] = [Color(0.72, 0.70, 0.64), Color(0.50, 0.66, 0.40), Color(0.38, 0.58, 0.78), Color(0.62, 0.45, 0.78), Color(0.86, 0.52, 0.24), Color(0.92, 0.76, 0.36)]
const CATEGORY_NAMES := {
	ingredient = "Ingredient", plant = "Plant", food = "Food", material = "Raw material", mineral = "Mineral", animal = "Animal product",
	monster = "Monster material", artifact = "Artifact", trade = "Trade good", tool = "Tool", medicine = "Medicine",
}

var id: StringName
var title := ""
var description := ""
var category: StringName
var food: StringName              ## Food group used by recipes: meat, fish, herb, dish ... Empty when it is not food.
var value := 1.0                  ## Reference price of one piece at plain quality.
var weight := 0.1                 ## Kilograms.
var bulk := 0.1                   ## Litres of pack space.
var rarity := 0
var stack := 20
var spoil_days := 0.0             ## Days until worthless at room temperature. 0 = keeps for ever.
var prep: Array[StringName] = []  ## Possible processing: chop, grind.
var two_handed := false           ## Carried in the arms instead of the pack.
var sellable := true


static func from_dict(key: String, d: Dictionary) -> ItemDef:
	var i := ItemDef.new()
	i.id = StringName(key)
	i.title = d.title
	i.description = d.description
	i.category = StringName(d.category)
	i.food = StringName(d.get("food", ""))
	i.value = d.value
	i.weight = d.weight
	i.bulk = d.bulk
	i.rarity = int(d.rarity)
	i.stack = int(d.stack)
	i.spoil_days = d.get("spoil_days", 0.0)
	i.two_handed = d.get("two_handed", false)
	i.sellable = d.get("sellable", true)
	for p: String in d.get("prep", []):
		i.prep.append(StringName(p))
	return i


func color() -> Color:
	return RARITY_COLORS[rarity]


## What it needs from a storage place, for the item card.
func storage_note() -> String:
	if spoil_days <= 0.0:
		return "Keeps indefinitely"
	return "Keeps %s days, three times longer in the cold chest" % (String.num(spoil_days, 1).trim_suffix(".0"))
