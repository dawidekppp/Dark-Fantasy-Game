class_name Projects
extends Node3D
## Things the shopkeeper can pay for so that the whole village gets better. Finished ones stand in the village and change how it works.

signal changed

const ALL := {
	lamps = {title = "Street lamps", coins = 220, goods = {iron_ingot = 2, lantern_oil = 6, plank = 4}, rank = 0, days = 1,
		text = "Lamps along the lanes. People dare to go out later, so the shop trades until ten in the evening."},
	market = {title = "Covered market", coins = 420, goods = {plank = 12, nails = 6, linen = 4}, rank = 1, days = 2,
		text = "A roofed market in the north of the village. A quarter more customers come by, and rain no longer keeps them away."},
	watch = {title = "Road watch", coins = 380, goods = {plank = 8, iron_ingot = 3, leather = 2}, rank = 1, days = 2,
		text = "A guard post by the eastern palisade, and riders on the roads. Predators keep a wide distance from the village."},
	infirmary = {title = "Infirmary", coins = 460, goods = {linen = 5, salve = 3, bandage = 6, plank = 6}, rank = 1, days = 2,
		text = "Beds and a healer. The tent heals wounds at once, and after a defeat you wake sooner and stronger."},
	depot = {title = "Carrier's depot", coins = 340, goods = {plank = 10, nails = 4, rope = 4}, rank = 1, days = 1,
		text = "Carriers load for the whole village at once. Supplies cost a sixth less."},
	guests = {title = "Guest rooms", coins = 620, goods = {plank = 10, blanket = 4, oak_stool = 2, candle = 6}, rank = 2, days = 3,
		text = "Travellers stay the night. More strangers walk the square, richer ones come to the shop, and they bring word of far places."},
}
## model, x, z, yaw in settlement space.
const MODELS := {
	lamps = [[&"lamp_post", 5.0, 31.0, 0.0], [&"lamp_post", -24.0, 26.5, 1.0], [&"lamp_post", 34.5, -9.5, 2.0], [&"lamp_post", -35.5, -20.5, 0.4], [&"lamp_post", 10.8, -31.0, 1.2], [&"lamp_post", 37.0, 32.0, 2.2], [&"lamp_post", -37.0, 1.8, 3.0], [&"lamp_post", -4.0, 47.5, 0.3]],
	market = [[&"pavilion", -11.5, 24.0, 0.2], [&"table_a", -10.4, 24.2, 0.2], [&"basket_a", -13.0, 22.8, 0.0], [&"crate_a", -13.6, 24.6, 0.4], [&"barrel_a", -9.2, 22.4, 0.0], [&"stall_cloth", -17.6, 25.4, 2.4]],
	watch = [[&"stake_wall", 52.5, 18.0, 1.3], [&"stake_wall", 52.0, 14.4, 1.7], [&"weapon_rack", 47.0, 21.0, -1.6], [&"campfire", 48.5, 18.2, 0.0], [&"stool_a", 49.9, 19.0, 0.0], [&"trough", 46.4, 24.2, 0.1]],
	infirmary = [[&"tent_a", 13.5, 32.6, 3.0], [&"barrel_a", 15.8, 31.2, 0.0], [&"bucket_a", 11.6, 30.6, 0.0], [&"bench_a", 16.6, 33.0, -1.5]],
	depot = [[&"wagon", 9.6, -36.8, 1.2], [&"crate_a", 13.4, -36.0, 0.2], [&"crate_b", 13.2, -37.4, 0.8], [&"sack_a", 12.0, -35.0, 0.0], [&"barrel_a", 6.8, -38.4, 0.0]],
	guests = [[&"lamp_post", -18.6, -2.6, 1.4], [&"bench_a", -17.9, 1.4, 1.57], [&"signpost", -17.4, 4.8, 1.2], [&"barrel_a", -19.0, -4.2, 0.0]],
}

var game: Gameplay
var done: Dictionary[String, bool] = {}
var building: Dictionary[String, int] = {}   ## id -> day on which it is ready
var _roots: Dictionary[String, Node3D] = {}
var _slow := 0.0


func setup(g: Gameplay) -> void:
	game = g
	var d := g.world.data
	var v := Vector2(7.4, -8.6).rotated(-d.settlement_rot)
	var h := Hotspot.make(self, Vector3(1.9, 2.0, 0.6), Vector3(0, 1.2, 0), func() -> String:
		var due := g.contracts.taken.filter(func(c: Dictionary) -> bool: return c.done).size()
		return "Read the village board   %s" % ("pay is waiting" if due > 0 else "%d contracts" % g.contracts.offers.size()), func() -> void: g.ui.open_board())
	h.position = Vector3(d.settlement.x + v.x, d.height_at(d.settlement.x + v.x, d.settlement.z + v.y), d.settlement.z + v.y)
	h.rotation.y = d.settlement_rot - 0.35


func has(id: String) -> bool:
	return done.has(id)


## Materials may lie in the pack or in the storeroom.
func stock(id: StringName) -> int:
	return game.pack.count(id) + game.shop.storage.count(id)


func missing(id: String) -> String:
	var p: Dictionary = ALL[id]
	if game.book.rank() < p.rank:
		return "Needs %s" % ShopBook.RANKS[p.rank].to_lower()
	if p.goods.keys().any(func(k: String) -> bool: return stock(StringName(k)) < p.goods[k]):
		return "Materials missing"
	return "" if game.book.money >= p.coins else "Not enough coins"


func start(id: String) -> bool:
	if done.has(id) or building.has(id) or missing(id) != "":
		return false
	var p: Dictionary = ALL[id]
	for k: String in p.goods:
		var n: int = p.goods[k]
		for inv: Inventory in [game.shop.storage, game.pack]:
			var part := mini(n, inv.count(StringName(k)))
			if part > 0:
				inv.remove_id(StringName(k), part)
				n -= part
	game.book.spend(p.coins)
	building[id] = game.world.env.day + int(p.days)
	game.sound(&"hammer")
	changed.emit()
	return true


func morning(day: int) -> void:
	for id: String in building.keys():
		if day >= building[id]:
			building.erase(id)
			finish(id)
			game.world.hud.announce(ALL[id].title, "Finished overnight")
			game.book.add_reputation(25.0)
			game.book.note("The village has %s now." % ALL[id].title.to_lower())
			game.count("projects")


func finish(id: String) -> void:
	done[id] = true
	if id == "watch":
		game.world.creatures.guarded = 260.0
	_raise(id)
	changed.emit()


func _raise(id: String) -> void:
	if _roots.has(id):
		return
	var d := game.world.data
	var root := Node3D.new()
	root.name = id
	add_child(root)
	_roots[id] = root
	var b := PlaceBuilder.new(d, root, d.settlement.x, d.settlement.z, d.settlement_rot, hash(id))
	for m: Array in MODELS[id]:
		b.put_now(m[0], m[1], m[2], m[3], {reach = 420.0})
	b.work(Time.get_ticks_usec() + 1000000)
	if id == "infirmary":
		var tent: Node3D = root.get_child(0)
		Hotspot.make(tent, Vector3(2.6, 1.8, 2.8), Vector3(0, 0.9, 0), func() -> String: return "" if game.world.player.health > 99.0 else "Let the healer see to your wounds", _heal, tent)


func _heal() -> void:
	game.world.player.health = 100.0
	game.sound(&"cloth")
	game.world.hud.toast("The healer hums while she sews. You feel whole again.")


func to_dict() -> Dictionary:
	return {done = done.keys(), building = building.duplicate()}


func from_dict(d: Dictionary) -> void:
	for id: String in d.get("done", []):
		if ALL.has(id):
			finish(id)
	for id: String in d.get("building", {}):
		if ALL.has(id):
			building[id] = int(d.building[id])
