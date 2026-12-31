class_name Outpost
extends RefCounted
## The trade of one hamlet or merchant camp: what it sells, what it pays well for, and how much coin it has left.

const KINDS := {
	hamlet = {
		purse = 260, people = 4,
		sells = {trout = 0.7, pike = 0.7, cod = 0.65, mussels = 0.65, sea_fennel = 0.75, salt = 0.7, seashell = 0.7, driftwood = 0.7, clay = 0.75, rope = 0.85, reed_bundle = 0.8, crab_meat = 0.75},
		wants = ["bread", "meat_stew", "meat_pie", "vegetable_soup", "cider", "flour", "cabbage", "linen", "candle", "blanket", "bandage", "salve", "fever_draught", "knife", "plank", "nails", "firewood", "leather_boots", "copper_pot", "oak_stool"],
	},
	merchant_camp = {
		purse = 800, people = 3,
		sells = {pepper = 0.8, spirit = 0.85, flax = 0.8, iron_ore = 0.85, copper_ore = 0.85, sulphur = 0.85, quartz = 0.85, honeycomb = 0.8, copper_ingot = 0.9, tallow = 0.85, recipe_page = 3.0, formula_page = 2.6, lantern_oil = 0.8},
		wants = ["wolf_pelt", "bear_pelt", "fur_cloak", "hoar_cloak", "antler", "tusk", "claw", "chitin_plate", "ancient_scale", "monster_eye", "silver_ring", "idol", "rune_tablet", "funeral_mask", "barrow_torc", "sun_disc", "abbey_chalice", "royal_seal", "gold_nugget", "amber", "star_iron", "ghost_orchid", "snow_lotus", "marble_bust", "old_kings_crown", "old_coin", "candlestick",
			"grave_perfume", "frost_ink", "keepsake_chest", "healing_potion", "stamina_potion", "berry_venison", "honey_cake", "short_sword", "fang_blade", "strongbox"],
	},
}
const FOLK := {
	hamlet = ["The nets were empty twice this week. Something bigger is feeding.", "Take the boat if you want. Bring it back if you can.", "Bread. We dream about bread out here.", "When the gulls go quiet, get off the beach."],
	merchant_camp = ["We never stay three nights. It's a rule older than the wagon.", "Pelts, idols, anything with a story. The south pays for stories.", "I sold a map once to a man who came back to complain. He was right.", "Keep the fire between you and the trees."],
}

var id := ""
var place := {}
var stock: Dictionary[StringName, int] = {}
var purse := 0
var sated: Dictionary[StringName, float] = {}   ## How much they already have of something, 0..0.6.
var day := -1


func _init(p: Dictionary) -> void:
	place = p
	id = p.id


func def() -> Dictionary:
	return KINDS[place.type]


## New goods come in every second day; what was sold here slowly gets used up.
func restock(today: int, rng: RandomNumberGenerator) -> void:
	if day >= 0 and today - day < 2:
		return
	var gone := maxi(today - day, 0) if day >= 0 else 9
	day = today
	purse = def().purse
	for k in sated.keys():
		sated[k] -= 0.07 * gone
		if sated[k] <= 0.0:
			sated.erase(k)
	stock.clear()
	for k: String in def().sells:
		var v := Items.of(StringName(k)).value
		if v > 30.0 or k.ends_with("_page"):
			if rng.randf() < 0.4:
				stock[StringName(k)] = 1
		elif rng.randf() < 0.75:
			stock[StringName(k)] = clampi(roundi(70.0 / v * rng.randf_range(0.6, 1.3)), 2, 14)


func price_to_buy(item: StringName) -> int:
	return maxi(ceili(Items.of(item).value * def().sells[String(item)]), 1)


func wants(item: StringName) -> bool:
	return String(item) in def().wants


## What they pay for one piece of this stack.
func offer(s: ItemStack) -> int:
	if not s.def().sellable or s.prep != &"" or def().sells.has(String(s.id)):
		return 0
	return maxi(floori(s.unit_value() * (1.32 if wants(s.id) else 0.6) * (1.0 - sated.get(s.id, 0.0))), 1)


## Sells up to n pieces out of an inventory. Returns the coins paid.
func buy_from(inv: Inventory, s: ItemStack, n: int) -> int:
	var paid := 0
	for i in mini(n, s.count):
		var o := offer(s)
		if o <= 0 or o > purse:
			break
		purse -= o
		paid += o
		sated[s.id] = minf(sated.get(s.id, 0.0) + clampf(s.def().value / 900.0, 0.012, 0.12), 0.6)
		inv.take(s, 1)
	return paid


func to_dict() -> Dictionary:
	return {stock = stock.duplicate(), purse = purse, sated = sated.duplicate(), day = day}


func from_dict(d: Dictionary) -> void:
	stock.clear()
	for k: String in d.get("stock", {}):
		if Items.has(StringName(k)) and def().sells.has(k):
			stock[StringName(k)] = int(d.stock[k])
	purse = int(d.get("purse", 0))
	for k: String in d.get("sated", {}):
		sated[StringName(k)] = d.sated[k]
	day = int(d.get("day", -1))
