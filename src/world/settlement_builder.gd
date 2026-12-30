class_name SettlementBuilder
extends RefCounted
## Lays out Hollowmere. A market square around the well with the player's shop, tavern and crafts; lanes to three gates;
## homes and gardens along the lanes; fields in the north; a palisade around it all.
## Coordinates are metres from the well, turned with the settlement. yaw 0 faces local +Z.

const S := PI          ## Facing north (towards -Z).
const E := PI * 0.5
const W := -PI * 0.5
## model, kind, name, x, z, yaw. The shop itself is placed separately in build().
const HOUSES := [
	[&"tavern", "tavern", "The Drowned Lantern", -25.5, 1.0, E],
	[&"smithy", "smithy", "Smithy", 25.5, -7.0, W],
	[&"apothecary", "workshop", "Apothecary", 27.5, 5.6, W],
	[&"workshop", "workshop", "Carpenter's workshop", -23.0, -17.5, E],
	[&"warehouse", "warehouse", "Warehouse", 19.5, -28.0, 0.0],
	[&"townhouse_a", "house", "Chandler's house", 13.0, 25.0, S],
	[&"townhouse_b", "house", "Weigher's house", 4.6, 26.0, S],
	[&"stone_house", "house", "Reeve's house", -5.8, 26.5, S],
	[&"ell_house", "house", "Weaver's house", 24.0, 35.5, S],
	[&"cottage_a", "house", "Midwife's cottage", 43.5, 15.5, 0.35],
	[&"cottage_b", "house", "Fletcher's cottage", 43.0, -4.0, W],
	[&"cottage_c", "house", "Herdsman's cottage", 38.0, -20.5, W - 0.4],
	[&"cottage_a", "house", "Old Brann's cottage", 6.5, 44.5, S],
	[&"cottage_b", "house", "Potter's cottage", -42.0, -14.0, E],
	[&"cottage_c", "house", "Ferryman's cottage", -43.5, 5.5, E + 0.2],
	[&"stone_house", "house", "Tanner's house", -31.0, -34.5, 0.7],
	[&"barn", "farm", "Barn", 41.0, -38.0, W],
	[&"granary", "farm", "Granary", 27.5, -46.5, 0.2],
	[&"chapel", "chapel", "Chapel of the Still Water", -17.0, 43.5, S - 0.25],
	[&"shed", "farm", "Tool shed", 6.0, -57.0, 0.0],
	[&"shed", "farm", "Net shed", -46.0, 26.0, 1.1],
	[&"sawmill", "works", "Sawmill", -33.0, 35.5, -2.57],
	[&"greenhouse", "works", "Greenhouse", 41.0, 43.0, -2.35],
	[&"tannery", "works", "Tannery", -25.0, -43.0, 0.6],
]
## Door (x, z) and a free spot indoors (x, z) in the model's own space.
const ENTRANCES := {
	cottage_a = [-1.09, 2.7, -1.0, 1.0], cottage_b = [-1.18, 2.6, -1.1, 1.0], cottage_c = [-0.99, 2.9, -0.9, 1.1], stone_house = [1.1, 2.9, 0.9, 1.0], townhouse_a = [-1.3, 3.3, -1.2, 1.9], townhouse_b = [-1.3, 3.3, -1.2, 1.9],
	ell_house = [1.6, 1.7, 1.9, 0.4], tavern = [0.0, 4.5, 0.2, 3.0], smithy = [-1.5, 4.2, 0.0, 0.8], apothecary = [3.6, 2.1, 3.4, 0.9], workshop = [-1.8, 1.2, -1.4, -0.4], warehouse = [0.0, 6.5, 0.0, 3.5], barn = [0.0, 5.5, 0.0, 2.5],
	granary = [0.0, 4.4, 0.0, 0.6], chapel = [0.0, 4.2, 0.0, 2.6], shed = [0.0, 1.9, 0.0, 0.4], shop = [0.0, 6.5, 0.0, 3.0],
	sawmill = [0.0, 3.4, 1.0, 1.05], greenhouse = [0.0, 4.6, 0.0, 0.0], tannery = [-2.0, 2.6, -2.0, 1.85],
}

var _b: PlaceBuilder


func _init(builder: PlaceBuilder) -> void:
	_b = builder


static func spawn_point(w: WorldData) -> Vector3:
	var v := Vector2(2.5, -5.0).rotated(-w.settlement_rot)
	var x := w.settlement.x + v.x
	var z := w.settlement.z + v.y
	return Vector3(x, w.height_at(x, z) + 0.3, z)


## Everything villagers can walk to: {id, kind, name, pos, door, inside, yaw}. Available before the models are built.
static func places(w: WorldData) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var to_world := func(x: float, z: float) -> Vector3:
		var v := Vector2(x, z).rotated(-w.settlement_rot)
		return Vector3(w.settlement.x + v.x, w.height_at(w.settlement.x + v.x, w.settlement.z + v.y), w.settlement.z + v.y)
	var list := HOUSES.duplicate()
	list.push_front([&"shop", "shop", "Your shop", 0.0, -19.0, 0.0])
	for i in list.size():
		var h: Array = list[i]
		var e: Array = ENTRANCES[String(h[0])]
		var door := Vector2(e[0], e[1] + 1.8).rotated(-h[5])
		var inside := Vector2(e[2], e[3]).rotated(-h[5])
		out.append({id = "%s_%d" % [h[0], i], kind = h[1], name = h[2], pos = to_world.call(h[3], h[4]), door = to_world.call(h[3] + door.x, h[4] + door.y), inside = to_world.call(h[3] + inside.x, h[4] + inside.y), yaw = w.settlement_rot + h[5]})
	out.append({id = "well", kind = "well", name = "Well", pos = to_world.call(0, 0), door = to_world.call(0, 2.2), inside = to_world.call(0, 2.2), yaw = w.settlement_rot})
	for m: Array in STALLS:
		var front := Vector2(0, 2.0).rotated(-m[3])
		var back := Vector2(0, -0.6).rotated(-m[3])
		out.append({id = String(m[0]), kind = "market", name = m[4], pos = to_world.call(m[1], m[2]), door = to_world.call(m[1] + front.x, m[2] + front.y), inside = to_world.call(m[1] + back.x, m[2] + back.y), yaw = w.settlement_rot + m[3]})
	for i in RoadNetwork.GATES.size():
		var a: float = RoadNetwork.GATES[i]
		var p: Vector3 = to_world.call(cos(a) * RoadNetwork.GATE_RADIUS, sin(a) * RoadNetwork.GATE_RADIUS)
		out.append({id = "gate_%d" % i, kind = "gate", name = GATE_NAMES[i], pos = p, door = to_world.call(cos(a) * 60.0, sin(a) * 60.0), inside = to_world.call(cos(a) * 60.0, sin(a) * 60.0), yaw = w.settlement_rot + atan2(cos(a), sin(a))})
	return out

const STALLS := [[&"stall_veg", 9.8, 11.5, -2.45, "Greengrocer's stall"], [&"stall_cloth", -10.2, 11.0, 2.4, "Cloth stall"], [&"stall_pots", 14.6, 2.0, -1.65, "Potter's stall"], [&"stall_fish", -13.4, -6.6, 1.2, "Fish stall"]]
const GATE_NAMES := ["River Gate", "Mere Gate", "Hill Gate"]


## The well and the shop appear at once, the rest is queued.
func build() -> void:
	_put(&"well", 0, 0, 0.3)
	# The shop at (0, -19) is built by src/shop/shop.gd.
	for h: Array in HOUSES:
		_b.put(h[0], h[3], h[4], h[5])
	_square()
	_walls()
	_gardens()
	_farm()
	_works()
	_edges()


func _put(id: StringName, x: float, z: float, yaw: float) -> Node3D:
	return _b.put_now(id, x, z, yaw)


func _square() -> void:
	for m: Array in STALLS:
		_b.put(m[0], m[1], m[2], m[3])
	_b.put(&"notice", 7.4, -8.6, -0.35)
	for l: Array in [[-6.8, -9.6, 2.6], [8.4, 6.4, 0.6], [-9.0, 6.0, 4.4], [13.2, -12.6, 3.6], [-17.0, 9.5, 0.4], [19.5, 14.5, 2.4], [33.0, 21.0, 0.6], [-30.0, 17.5, 2.6], [-12.5, -36.0, 1.6], [-14.6, -50.0, 1.4], [44.5, 28.5, 3.6], [-45.0, 27.0, 0.4], [30.5, -17.5, 1.8], [8.0, 36.0, 0.2]]:
		_b.put(&"lamp_post", l[0], l[1], l[2])
	for b: Array in [[-3.4, 4.4, 2.5], [4.2, 4.0, -2.4], [-18.6, 6.6, E]]:
		_b.put(&"bench_a", b[0], b[1], b[2])
	_b.put(&"wagon", 13.4, -17.2, 0.5)
	_b.put(&"handcart", -8.0, 14.6, 2.2)
	_b.put(&"trough", -17.6, -4.6, 0.1)
	for c: Array in [[&"barrel_a", 11.9, 10.4], [&"barrel_a", 12.6, 11.0], [&"crate_a", 11.6, -20.4], [&"crate_b", 12.4, -21.3], [&"sack_a", 11.2, -21.6], [&"crate_a", -12.2, 12.4], [&"basket_a", -8.6, 12.6], [&"barrel_a", -14.8, -8.6], [&"bucket_a", 1.5, 1.2]]:
		_b.put(c[0], c[1], c[2], _b.rng.randf() * TAU)
	# A few old trees keep the square from looking bare.
	for t: Array in [[&"oak_b", -15.5, 17.0, 0.72], [&"birch_a", 17.6, -14.2, 0.62], [&"maple_a", -33.0, -8.0, 0.66], [&"birch_b", 34.0, 10.5, 0.7], [&"oak_a", -3.0, 39.5, 0.7], [&"willow_a", -47.5, 15.0, 0.75], [&"maple_a", 33.5, 46.0, 0.72], [&"birch_a", -39.0, -26.0, 0.75], [&"pine_b", 16.0, 48.5, 0.7], [&"oak_b", 50.5, -14.5, 0.7]]:
		_b.put(t[0], t[1], t[2], _b.rng.randf() * TAU, {size = t[3], reach = 1400.0})


## Palisade with a gatehouse over each road.
func _walls() -> void:
	var r := RoadNetwork.GATE_RADIUS
	var step := 3.55 / r
	var spots := []
	for k in int(TAU / step) + 1:
		var a := k * TAU / (int(TAU / step) + 1)
		var free := true
		for g: float in RoadNetwork.GATES:
			free = free and absf(angle_difference(a, g)) > 5.55 / r
		if free:
			spots.append([cos(a) * r, sin(a) * r, atan2(cos(a), sin(a)), 1.0])
	_b.many(&"palisade", spots, 900.0)
	for g: float in RoadNetwork.GATES:
		var out := atan2(cos(g), sin(g))
		_b.put(&"gatehouse", cos(g) * r, sin(g) * r, out)
		for side: float in [-1.0, 1.0]:   # Short wings close the gap between gatehouse and palisade.
			var w := g + side * 5.0 / r
			_b.put(&"signpost" if side > 0.0 else &"barrel_a", cos(w) * (r + (7.0 if side > 0.0 else -3.0)), sin(w) * (r + (7.0 if side > 0.0 else -3.0)), out)


## Kitchen gardens with wattle fences beside the cottages.
func _gardens() -> void:
	var fence := []
	var rows := {crop_cabbage = [], crop_pumpkin = []}
	for g: Array in [[35.0, 26.5, 0.35, 3, 3], [47.0, 4.5, 0.0, 2, 3], [-34.5, -4.0, 0.1, 2, 3], [-37.0, 15.0, 0.2, 3, 2], [15.0, 38.0, 0.0, 2, 3], [-9.5, 36.0, 0.0, 2, 2]]:
		var w: float = g[3] * 1.5 + 0.6
		var d: float = g[4] * 1.5 + 0.2
		for i in g[3]:
			for s: float in [-1.0, 1.0]:
				if not (s > 0.0 and i == 0):   # Way in.
					fence.append(_turn(g, (i - (g[3] - 1) * 0.5) * 3.05, s * d, 0.0))
		for i in g[4]:
			for s: float in [-1.0, 1.0]:
				fence.append(_turn(g, s * w, (i - (g[4] - 1) * 0.5) * 3.05, E))
		for j in int(d * 2.0 / 1.25) - 1:
			for i in g[3] - 1:
				rows["crop_pumpkin" if (j / 2) % 2 == 1 else "crop_cabbage"].append(_turn(g, (i - (g[3] - 2) * 0.5) * 3.2, -d + 1.2 + j * 1.25, 0.0))
		_b.put(&"scarecrow" if g[3] == 3 else &"beehive", g[0], g[1] - 0.6, g[2] + 0.4)
	_b.many(&"fence_wattle", fence, 200.0)
	for id: String in rows:
		_b.many(StringName(id), rows[id], 130.0)


func _turn(g: Array, x: float, z: float, yaw: float) -> Array:
	var v := Vector2(x, z).rotated(-g[2])
	return [g[0] + v.x, g[1] + v.y, g[2] + yaw]


## Ploughed field, hay and tools in the north-east.
func _farm() -> void:
	var rows := {crop_cabbage = [], crop_pumpkin = []}
	for j in 11:
		for i in range(3, 6):   # The western half has the beds that can be leased.
			var x := 1.5 + i * 3.3
			var z := -52.5 + j * 1.45
			if Vector2(x, z).length() < 58.0:
				rows["crop_pumpkin" if j > 6 else "crop_cabbage"].append([x, z, 0.0])
	for id: String in rows:
		_b.many(StringName(id), rows[id], 170.0)
	var fence := []
	for i in 7:
		fence.append([-1.6, -52.0 + i * 3.1 - 1.0, E])
	for i in 6:
		if i != 1:   # Way in to the beds.
			fence.append([1.5 + i * 3.1, -35.4, 0.0])
	_b.many(&"fence_rail", fence, 260.0)
	_b.put(&"scarecrow", 9.0, -45.5, 0.5)
	for h: Array in [[49.5, -30.0], [51.5, -26.0], [34.0, -47.0]]:
		_b.put(&"hayrick", h[0], h[1], h[0])
	_b.put(&"handcart", 23.5, -39.0, 1.9)
	_b.put(&"hay_bale", 34.0, -33.5, 0.4)
	_b.put(&"hay_bale", 33.2, -32.3, 1.3)
	_b.put(&"trough", 45.5, -47.0, 0.7)


## Supplies crate, goods rack, notice board and beds of every place where something is made.
func _works() -> void:
	for key: String in WorksData.works():
		var d: Dictionary = WorksData.works()[key]
		for part: Array in [["input", &"crate_b"], ["output", &"goods_rack"], ["board", &"works_board"]]:
			if d.has(part[0]) and not d[part[0]].is_empty():
				_at(d.place, part[1], d[part[0]])
		for b: Array in d.get("beds", []):
			_at(d.place, &"bed_soil", b)
	_at("sawmill", &"sawbench", [0.6, 0.1, -0.1, 0.0])
	_at("tannery", &"hidebeam", [-2.0, 0.06, 0.75, 0.0])
	_at("apothecary", &"athanor", [-2.3, 0.34, 0.5, E])


## Puts a model at [x, height, z, yaw] in the space of a building. Height 0 means on the ground.
func _at(place: String, id: StringName, at: Array) -> void:
	var o := origin_of(place)
	var v := Vector2(at[0], at[2]).rotated(-o.z)
	var opt := {reach = 90.0}
	if at[1] > 0.0 and place != "field":
		opt.y = _b.ground(o.x, o.y).y + at[1]
	_b.put(id, o.x + v.x, o.y + v.y, o.z + at[3], opt)


## Where a place stands in settlement space: x, z, yaw. "field" is the settlement itself.
static func origin_of(place: String) -> Vector3:
	for h: Array in HOUSES:
		if String(h[0]) == place:
			return Vector3(h[3], h[4], h[5])
	return Vector3.ZERO


## Graves behind the chapel, stores, and the small mess of a lived-in place.
func _edges() -> void:
	var kinds: Array[StringName] = [&"grave_a", &"grave_b", &"grave_c", &"grave_a"]
	for i in 12:
		var x := -29.5 + (i % 4) * 2.4 + _b.rng.randf_range(-0.3, 0.3)
		var z := 42.5 + (i / 4) * 3.1 + _b.rng.randf_range(-0.3, 0.3)
		_b.put(kinds[_b.rng.randi() % 4], x, z, S + _b.rng.randf_range(-0.12, 0.12))
	_b.put(&"boat", -51.0, 22.0, 0.6)
	_b.put(&"net_rack", -47.5, 31.5, 0.5)
	_b.put(&"fish_rack", -42.0, 33.0, 0.2)
	_b.put(&"woodpile", -38.5, -19.5, E)
	_b.put(&"lumber", -14.0, -22.5, 0.4)
	_b.put(&"chopping", 39.0, 8.5, 0.8)
	_b.put(&"campfire", -17.5, -27.5, 0.0)
	for s: Array in [[-16.0, -27.0, 1.0], [-18.6, -26.2, 2.6], [-18.4, -29.0, 4.2]]:
		_b.put(&"stool_a", s[0], s[1], s[2])
