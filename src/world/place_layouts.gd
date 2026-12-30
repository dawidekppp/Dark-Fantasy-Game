class_name PlaceLayouts
extends RefCounted
## What stands at each kind of point of interest. Layouts vary with the place's own random numbers, so no two are identical.
## Local coordinates in metres, yaw 0 faces local +Z (the way in, where there is one).

const S := PI
const E := PI * 0.5
const W := -PI * 0.5

var _b: PlaceBuilder
var _r: RandomNumberGenerator


func _init(builder: PlaceBuilder) -> void:
	_b = builder
	_r = builder.rng


func build(type: String) -> void:
	_b.lived_in = type in ["hamlet", "merchant_camp", "watchtower", "cave_rock", "cave_sea", "shrine", "swamp_hut", "lighthouse", "mine", "landing"]
	if type.begins_with("cave"):
		_cave(type)
	elif has_method("_" + type):
		call("_" + type)
	else:
		push_error("No layout for place type '%s'" % type)


func _f(a: float, b: float) -> float:
	return _r.randf_range(a, b)


func _any(list: Array) -> StringName:
	return list[_r.randi() % list.size()]


## Scatters models in a ring, keeping clear of the entrance side.
func _scatter(ids: Array, count: int, r0: float, r1: float, opt := {}) -> void:
	for i in count:
		var a := _r.randf() * TAU
		var d := _f(r0, r1)
		var o := opt.duplicate()
		if o.has("sizes"):
			o.size = _f(o.sizes.x, o.sizes.y)
		_b.put(_any(ids), cos(a) * d, sin(a) * d, _r.randf() * TAU, o)


func _fence(id: StringName, x0: float, z0: float, x1: float, z1: float, gaps := 0.0) -> void:
	var d := Vector2(x1 - x0, z1 - z0)
	var n := maxi(1, roundi(d.length() / 3.1))
	var spots := []
	for i in n:
		if _r.randf() >= gaps:
			var p := Vector2(x0, z0) + d * (i + 0.5) / n
			spots.append([p.x, p.y, -d.angle() + (_f(-0.06, 0.06) if gaps > 0.0 else 0.0)])
	_b.many(id, spots, 240.0)


# ---------------------------------------------------------------- people live or work here

## Fishing hamlet: cottages in a loose row above the beach, racks and boats, and a jetty into the sea (towards local +Z).
func _hamlet() -> void:
	var homes: Array[StringName] = [&"cottage_a", &"cottage_c", &"cottage_b", &"stone_house", &"cottage_c", &"cottage_a"]
	var spots := [[-24.0, -6.0, 0.35], [-8.0, -15.0, 0.1], [9.0, -14.0, -0.15], [24.0, -5.0, -0.5], [-22.0, 13.0, 1.2], [22.0, 14.0, -1.3]]
	for i in spots.size():
		_b.put(homes[i], spots[i][0], spots[i][1], spots[i][2] + _f(-0.08, 0.08))
	_b.put(&"well", 0.0, -2.0, _f(0, 6))
	_b.put(&"lamp_post", -4.5, 5.0, 1.0)
	_b.put(&"lamp_post", 11.0, 1.0, 2.6)
	for q: Array in [[&"net_rack", -10.0, 9.0, 0.2], [&"net_rack", -5.0, 13.0, 0.4], [&"fish_rack", 7.0, 11.0, -0.2], [&"fish_rack", 11.5, 12.5, 0.1], [&"barrel_a", 4.0, 9.0, 0.0], [&"barrel_a", 4.8, 9.6, 1.0], [&"crate_b", 3.6, 10.4, 0.4], [&"basket_a", 8.6, 9.0, 0.0], [&"bench_a", -2.5, -5.0, 0.2], [&"boat", -14.0, 20.0, 0.9], [&"boat_broken", 27.0, 25.0, 2.2], [&"campfire", 0.0, 17.0, 0.0], [&"cauldron_tripod", 0.0, 17.0, 0.0], [&"stool_a", 1.6, 17.6, 0.0], [&"stool_a", -1.4, 16.2, 0.0], [&"woodpile", 15.0, -16.5, S], [&"stall_fish", 14.0, 6.5, -0.9]]:
		_b.put(q[0], q[1], q[2], q[3])
	_fence(&"fence_wattle", -31.0, -13.0, -16.0, -21.0)
	_fence(&"fence_wattle", 17.0, -21.0, 31.0, -12.0)
	_b.after(_jetty)


## Finds the waterline and runs a jetty out until it is deep enough for boats.
func _jetty() -> void:
	var z := 16.0
	while z < 210.0 and _b.ground(3.0, z).y > 0.35:
		z += 2.0
	if z >= 210.0:
		return
	var opt := {y = 0.25, reach = 500.0}
	for i in 8:
		_b.put(&"dock", 3.0, z + i * 4.0, 0.0, opt)
		if _b.ground(3.0, z + i * 4.0).y < -2.6 and i > 3:
			break
	_b.put(&"boat", 6.0, z + 13.0, _f(-0.2, 0.2), {y = -0.12, reach = 500.0})
	_b.put(&"boat", 0.2, z + 18.0, S + _f(-0.2, 0.2), {y = -0.12, reach = 500.0})
	_b.put(&"boat", 9.0, z - 7.0, 1.1, {reach = 400.0})
	_b.put(&"net_rack", -3.0, z - 9.0, 0.3)
	_b.put(&"barrel_a", 2.3, z + 5.0, 0.0, {y = 1.18})
	_b.put(&"crate_a", 3.6, z + 9.0, 0.3, {y = 1.18})
	_b.put(&"lamp_post", 5.4, z - 3.0, -1.2)


func _merchant_camp() -> void:
	_b.put(&"pavilion", -5.5, -4.5, 0.6)
	_b.put(&"tent_a", 5.6, -5.6, -0.5)
	_b.put(&"tent_a", 8.6, 0.4, -1.3)
	_b.put(&"wagon", -8.6, 3.4, 2.0 + _f(-0.2, 0.2))
	_b.put(&"wagon", 2.2, -9.8, 1.4 + _f(-0.2, 0.2))
	_b.put(&"campfire", 0.0, 0.0)
	_b.put(&"cooking_spit", 0.0, 0.0, 0.5)
	for q: Array in [[&"bench_a", 0.2, 2.1, S], [&"stool_a", -1.9, 0.6, 0.0], [&"stool_a", 1.7, -1.0, 0.0], [&"rug_a", -5.2, -2.4, 0.5], [&"table_a", -4.0, -1.5, 0.6], [&"mugs", -4.0, -1.5, 0.0], [&"barrel_a", -7.4, -1.2, 0.0], [&"barrel_a", -8.0, -0.6, 0.0], [&"crate_a", 3.6, -7.6, 0.4], [&"crate_b", 4.5, -8.4, 0.9], [&"sack_a", -6.6, 1.6, 0.3], [&"sack_a", -6.0, 2.2, 2.3], [&"lamp_post", 3.6, 4.2, 2.2], [&"signpost", 5.8, 7.6, 0.4], [&"trough", -2.0, 7.0, 0.3], [&"stall_cloth", 6.6, 4.9, -2.3]]:
		_b.put(q[0], q[1], q[2], q[3], {up = 0.75} if q[0] == &"mugs" else {})


func _watchtower() -> void:
	_b.put(&"watchtower", 0.0, 0.0)
	for i in 5:
		var a := 2.4 + i * 0.75
		_b.put(&"stake_wall", cos(a) * 9.0, sin(a) * 9.0, atan2(cos(a), sin(a)))
	_b.put(&"tent_a", -5.6, -2.4, 1.1)


func _swamp_hut() -> void:
	_b.put(&"swamp_hut", 0.0, 0.0, 0.0, {y = maxf(_b.ground(0, 0).y, 0.0)})
	_b.put(&"boat", 4.6, 5.6, _f(0, 6), {y = maxf(_b.ground(4.6, 5.6).y, -0.12)})
	_b.put(&"signpost", 3.2, 11.0, 0.2)
	_scatter([&"toxic_a", &"mushroom_glow"], 7, 6.0, 12.0, {reach = 90.0})


func _shrine() -> void:
	_b.put(&"shrine", 0.0, 0.0)
	_b.put(&"bench_a", 2.6, 1.6, -0.9)
	_b.put(_any([&"willow_a", &"birch_a", &"thorn_a"]), -3.6, -2.6, _f(0, 6), {size = 0.6, reach = 1400.0})
	_scatter([&"foxglove_a", &"daisy_a", &"poppy_a"], 9, 1.6, 4.5, {reach = 80.0})


# ---------------------------------------------------------------- abandoned and ruined

func _farmstead() -> void:
	_b.put(&"house_abandoned", -9.0, -8.0, 0.25)
	_b.put(&"windmill", 15.0, -15.0, -0.35, {lived_in = false})
	_b.put(&"barn", -16.0, 13.0, 1.8, {lived_in = false})
	_b.put(&"wagon_broken", 3.0, -2.0, _f(0, 6))
	_b.put(&"well", 2.5, 7.0, 0.5)
	_b.put(&"hayrick", -4.0, 18.0, 0.0, {size = 0.8})
	_b.put(&"scarecrow", 14.0, 11.0, 0.4)
	_b.put(&"scarecrow", 21.0, 4.0, 2.0, {tilt = Basis(Vector3(1, 0, 0), 0.35)})
	_fence(&"fence_broken", 7.0, 2.0, 26.0, 0.0, 0.25)
	_fence(&"fence_rail", 26.0, 0.0, 27.0, 20.0, 0.3)
	_fence(&"fence_broken", 27.0, 20.0, 8.0, 21.0, 0.35)
	_fence(&"wall_broken", -24.0, -16.0, -24.0, 6.0, 0.2)
	_fence(&"wall_broken", -20.0, -20.0, 2.0, -21.0, 0.2)
	var rows := []
	for j in 7:
		for i in 5:
			if _r.randf() < 0.45:
				rows.append([10.0 + i * 3.3, 4.0 + j * 2.1, _f(-0.05, 0.05)])
	_b.many(&"crop_pumpkin", rows, 150.0)
	_scatter([&"barrel_a", &"crate_b", &"bucket_a", &"wheel_a", &"hay_bale"], 7, 6.0, 20.0)


func _ruin_house() -> void:
	if _r.randf() < 0.5:
		_b.put(&"house_burned", 0.0, 0.0, 0.0, {reach = 900.0})
		_b.put(&"dead_a", -7.5, 3.5, _f(0, 6), {size = 0.8, reach = 1400.0})
	else:
		_b.put(&"house_abandoned", 0.0, 0.0, 0.0, {reach = 900.0})
	_fence(&"fence_broken", -9.0, 7.5, 9.0, 7.0, 0.35)
	_fence(&"wall_broken", 9.5, 6.0, 9.5, -7.0, 0.3)
	_b.put(&"well", 6.5, 4.5, _f(0, 6))
	if _r.randf() < 0.6:
		_b.put(&"wagon_broken", -8.0, 6.0, _f(0, 6))
	_scatter([&"barrel_a", &"bucket_a", &"crate_b", &"wheel_a", &"bones_human"], 5, 6.0, 9.0)
	_scatter([&"bush_thorn", &"ivy_a", &"bush_a"], 8, 5.0, 11.0, {reach = 140.0})


func _ruin_cabin() -> void:
	var whole := _r.randf() < 0.35
	_b.put(&"cabin" if whole else &"cabin_ruin", 0.0, 0.0, 0.0, {reach = 700.0})
	_scatter([&"stump_b", &"log_b", &"branches_a"], 5, 5.0, 10.0, {reach = 140.0})
	_b.put(&"campfire_cold", -4.5, 4.5)
	_b.put(&"stool_a", -5.6, 5.4, 0.0, {tilt = Basis(Vector3(1, 0, 0), 1.45), up = 0.18})
	if _r.randf() < 0.5:
		_b.put(&"handcart", 5.0, 3.0, _f(0, 6))
	_b.put(&"mushroom_b", 3.4, -4.2, 0.0, {reach = 70.0})


func _camp() -> void:
	_b.put(&"tent_torn", -2.6, -1.8, 0.5)
	if _r.randf() < 0.6:
		_b.put(&"tent_a", 2.8, -2.4, -0.5)
	_b.put(&"campfire_cold", 0.0, 1.4)
	if _r.randf() < 0.5:
		_b.put(&"cauldron_tripod", 0.0, 1.4)
	_b.put(&"log_b", 0.4, 3.6, E + _f(-0.2, 0.2), {size = 0.6})
	_scatter([&"crate_b", &"barrel_a", &"sack_a", &"bucket_a", &"basket_a", &"arms_ground", &"bones_human"], 5, 3.2, 6.5)
	if _r.randf() < 0.4:
		_b.put(&"wagon_broken", 6.0, 2.0, _f(0, 6))


func _graveyard() -> void:
	var kinds: Array[StringName] = [&"grave_a", &"grave_a", &"grave_b", &"grave_c"]
	for j in 4:
		for i in 7:
			if _r.randf() < 0.8:
				var fallen := _r.randf() < 0.16
				_b.put(_any(kinds), (i - 3) * 2.9 + _f(-0.4, 0.4), (j - 1.5) * 4.0 + _f(-0.3, 0.3), _f(-0.18, 0.18), {tilt = Basis(Vector3(1, 0, 0), _f(0.3, 0.7)) if fallen else Basis.IDENTITY})
	_b.put(&"tomb", -6.0, -10.0, 0.1)
	_b.put(&"tomb", 5.0, -10.5, -0.1)
	_b.put(&"statue_broken" if _r.randf() < 0.5 else &"statue_a", 0.0, -11.5, 0.0)
	_b.put(&"dead_a", 10.5, -7.0, _f(0, 6), {size = 0.8, reach = 1400.0})
	_b.put(&"thorn_a", -11.0, 4.0, _f(0, 6), {size = 0.7, reach = 1400.0})
	_fence(&"wall_broken", -13.5, 11.0, -3.0, 11.0, 0.1)
	_fence(&"wall_broken", 3.0, 11.0, 13.5, 11.0, 0.1)
	_fence(&"wall_stone", 13.5, 11.0, 13.5, -13.0, 0.12)
	_fence(&"wall_stone", -13.5, -13.0, -13.5, 11.0, 0.12)
	_fence(&"wall_broken", 13.5, -13.0, -13.5, -13.0, 0.15)
	_b.put(&"gallows", 17.5, 8.0, _f(0, 6))


func _battlefield() -> void:
	for i in 11:
		var a := _r.randf() * TAU
		var d := _f(3.0, 24.0)
		_b.put(&"bones_human", cos(a) * d, sin(a) * d, _f(0, 6))
	_scatter([&"arms_ground"], 12, 2.0, 24.0)
	_scatter([&"war_banner"], 6, 3.0, 20.0)
	for i in 6:
		_b.put(&"stake_wall", -14.0 + i * 5.2 + _f(-0.8, 0.8), -9.0 + sin(i * 1.3) * 2.0, _f(-0.3, 0.3))
	_b.put(&"wagon_broken", 6.0, 5.0, _f(0, 6))
	_b.put(&"wagon_broken", -11.0, 9.0, _f(0, 6))
	_b.put(&"tent_torn", 14.0, 12.0, 2.2)
	_b.put(&"dead_a", 1.0, 15.0, 0.0, {size = 0.7, reach = 1400.0})


# ---------------------------------------------------------------- ancient

func _ruin_tower() -> void:
	_b.put(&"tower_ruin", 0.0, 0.0)
	_fence(&"ruin_wall_low", -13.0, 7.0, -4.0, 9.0, 0.2)
	_b.put(&"ruin_corner", 9.0, -6.5, 0.4 + S)
	_scatter([&"slabs_a", &"boulder_a", &"rock_a"], 4, 8.0, 13.0, {sizes = Vector2(0.4, 0.7), sink = 0.3})
	_scatter([&"ivy_a", &"bush_thorn"], 8, 5.2, 9.0, {reach = 120.0})


func _ruin_arch() -> void:
	_b.put(&"ruin_gate", 0.0, 0.0)
	_b.put(&"ruin_wall_arch", -8.2, -0.5, 0.05)
	_b.put(&"ruin_wall_low", -13.2, -1.0, 0.1)
	_b.put(&"ruin_wall_low" if _r.randf() < 0.5 else &"ruin_wall_arch", 8.4, 0.3, -0.06)
	_b.put(&"paving", 0.0, 0.0)
	_b.put(&"paving", 0.6, 5.0, 0.4)
	_b.put(&"statue_a" if _r.randf() < 0.4 else &"statue_broken", 5.2, 6.4, -0.8)
	_b.put(&"column_fallen", -5.0, 5.5, _f(0, 6))
	_scatter([&"ivy_a", &"bush_a"], 6, 4.0, 11.0, {reach = 120.0})


func _stone_circle() -> void:
	var n := _r.randi_range(8, 11)
	var stones: Array[StringName] = [&"standing_a", &"standing_b", &"standing_c", &"standing_d"]
	for i in n:
		var a := i * TAU / n
		var fallen := _r.randf() < 0.14
		_b.put(stones[i % 4], cos(a) * 9.0, sin(a) * 9.0, atan2(-cos(a), -sin(a)), {size = _f(0.95, 1.5), sink = 0.5 if not fallen else -0.15, reach = 900.0,
			tilt = Basis(Vector3(cos(a), 0, sin(a)), _f(-0.12, 0.12)) if not fallen else Basis(Vector3(cos(a), 0, -sin(a)), 1.4)})
	_b.put(&"dolmen" if _r.randf() < 0.5 else &"obelisk", 0.0, 0.0, 0.0, {reach = 900.0})
	_scatter([&"candle_lit"], 5, 2.2, 3.4, {lived_in = true, reach = 60.0})
	_scatter([&"mushroom_glow", &"mushroom_red"], 7, 10.0, 13.0, {reach = 90.0})


## Colonnade on a stepped platform with a sunken pool, walls behind it and statues at the front.
func _temple() -> void:
	_b.put(&"temple_base", 0.0, 0.0, 0.0, {sink = 0.0})
	var up := {up = 0.6}
	for i in 6:
		for s: float in [-1.0, 1.0]:
			var id: StringName = [&"column_a", &"column_a", &"column_a", &"column_broken", &"column_broken"][_r.randi() % 5]
			_b.put(id, s * 6.6, -10.0 + i * 4.0, _f(0, 6), up)
	_b.put(&"column_fallen", 2.4, 6.5, 0.8, up)
	_b.put(&"temple_eye", 0.0, 1.0, 0.0, {up = 0.6, lived_in = true})
	_b.put(&"ruin_wall_arch", -4.0, -12.0, 0.0, up)
	_b.put(&"ruin_wall_arch", 4.0, -12.0, 0.0, up)
	_b.put(&"altar", 0.0, -9.4, 0.0, up)
	_b.put(&"sarcophagus", -3.6, -7.6, 0.2, up)
	_b.put(&"sarcophagus", 3.6, -7.6, -0.2, up)
	for s: float in [-1.0, 1.0]:
		_b.put(&"statue_a" if s > 0.0 else &"statue_broken", s * 5.0, 17.5, 0.0)
		_b.put(&"brazier", s * 2.6, 11.0, 0.0, {up = 0.6, lived_in = true})
		_b.put(&"obelisk", s * 13.5, -4.0, 0.0, {reach = 1200.0})
	_scatter([&"slabs_a", &"ruin_wall_low"], 4, 15.0, 19.0, {sizes = Vector2(0.6, 0.9), sink = 0.2})
	_scatter([&"ivy_a", &"roots_a", &"fern_b"], 14, 10.0, 17.0, {reach = 120.0})


func _giant_bones() -> void:
	_b.put(&"giant_skull", 0.6, 9.5, 0.2, {size = 1.9, sink = 0.7, reach = 1300.0})
	_b.put(&"giant_ribs", 0.0, 2.0, 0.05, {size = 1.15, sink = 0.3, reach = 1300.0})
	_scatter([&"bones_a", &"bones_human"], 7, 6.0, 15.0)
	_b.put(&"arms_ground", 3.4, 13.0, 0.8)
	_b.put(&"campfire_cold", -5.4, 10.5)


func _shipwreck() -> void:
	_b.put(&"shipwreck", 0.0, 0.0, 0.0, {y = maxf(_b.ground(0, 0).y, -0.4) - 0.4})
	_scatter([&"driftwood_a", &"barrel_a", &"crate_b", &"driftwood_a"], 8, 9.0, 16.0)
	_b.put(&"boat_broken", -9.0, -8.0, _f(0, 6))
	_b.put(&"campfire_cold", -7.5, -12.0)


## A cave the player can walk into. The tunnel mouth points downhill.
func _cave(type: String) -> void:
	_b.put(StringName(type), 0.0, 0.0, 0.0, {sink = 0.05, reach = 1600.0})
	if type == "cave_ice":
		for s: float in [-1.0, 1.0]:
			_b.put(&"ice_spires", s * 8.5, 14.0 + s, _f(0, 6), {size = _f(0.7, 1.2), reach = 600.0})
	elif type == "cave_rock":
		_b.put(&"handcart", 4.2, 16.5, 0.7)
		_b.put(&"lamp_post", -3.8, 15.5, 1.2)
		_b.put(&"crate_a", 5.6, 14.6, 0.3)
	else:
		_b.put(&"boat", 5.0, 19.0, _f(0, 6))
		_b.put(&"net_rack", -5.5, 17.0, 0.4)
		_b.put(&"sea_stack_a", 24.0, 24.0, _f(0, 6), {sink = 1.5, reach = 1800.0})
	_scatter([&"boulder_a", &"slabs_a"] if type != "cave_ice" else [&"rock_snow_a"], 5, 15.0, 20.0, {sizes = Vector2(0.5, 1.0), sink = 0.4})


# ---------------------------------------------------------------- landmarks added in version 0.4

## Ruined castle: keep in the middle of a walled court, gate towards local +Z.
func _castle() -> void:
	_b.put(&"castle_keep", 0.0, -9.0)
	_b.put(&"castle_gate", 0.0, 22.0)
	for t: Array in [[-22.0, 22.0], [22.0, 22.0], [-22.0, -22.0], [22.0, -22.0]]:
		_b.put(&"castle_tower", t[0], t[1], _f(0, 6))
	var walls := []
	for s: float in [-1.0, 1.0]:
		walls.append([s * 14.5, 22.0, 0.0])
	for i in 4:
		walls.append([-13.5 + i * 9.0, -22.0, S])
		walls.append([-22.0, -13.5 + i * 9.0, W])
		walls.append([22.0, -13.5 + i * 9.0, E])
	for w: Array in walls:
		if _r.randf() < 0.9:
			_b.put(&"castle_wall_broken" if _r.randf() < 0.42 else &"castle_wall", w[0], w[1], w[2], {reach = 1500.0})
	for q: Array in [[&"well", 11.0, 6.0, 0.3], [&"tent_torn", -12.0, 8.0, 0.8], [&"campfire_cold", -9.0, 11.0, 0.0], [&"wagon_broken", 9.0, 14.0, 1.2], [&"statue_broken", 5.0, 3.0, 0.2], [&"ruin_corner", -17.0, -14.0, 0.0], [&"gallows", 14.0, -2.0, 2.0]]:
		_b.put(q[0], q[1], q[2], q[3])
	_scatter([&"arms_ground", &"bones_human", &"war_banner", &"barrel_a", &"crate_b"], 14, 9.0, 18.0)
	_scatter([&"ivy_a", &"bush_thorn"], 16, 15.0, 21.0, {reach = 140.0})


## A whole village that was left in one night.
func _lost_village() -> void:
	for q: Array in [[&"house_burned", -20.0, -9.0, 0.5], [&"house_abandoned", -7.0, -19.0, 0.1], [&"house_abandoned", 12.0, -18.0, -0.3], [&"house_burned", 23.0, -3.0, -1.4], [&"house_abandoned", 20.0, 15.0, -2.2], [&"cabin_ruin", -22.0, 10.0, 1.6], [&"house_burned", -9.0, 21.0, 2.9]]:
		_b.put(q[0], q[1], q[2], q[3] + _f(-0.1, 0.1), {reach = 900.0})
	_b.put(&"well", 0.0, 0.0)
	_b.put(&"gallows", 4.5, 3.0, 0.9)
	for q: Array in [[&"signpost", 6.0, 26.0, 0.2], [&"wagon_broken", -3.0, 8.0, 0.7], [&"stall_cloth", 7.0, -6.0, -0.7], [&"campfire_cold", -4.0, -5.0, 0.0], [&"trough", -7.0, 2.0, 0.4], [&"dead_a", 11.0, 6.0, 0.0], [&"scarecrow", 1.6, 1.2, 2.4]]:
		_b.put(q[0], q[1], q[2], q[3], {reach = 1400.0} if q[0] == &"dead_a" else {})
	for i in 5:
		_b.put(&"grave_c", 9.0 + i * 2.2, 24.0 + _f(-0.4, 0.4), S + _f(-0.2, 0.2))
	_fence(&"fence_broken", -27.0, -16.0, -14.0, -25.0, 0.3)
	_fence(&"wall_broken", 28.0, -10.0, 28.0, 12.0, 0.35)
	_fence(&"fence_broken", -29.0, 3.0, -25.0, 20.0, 0.3)
	_scatter([&"barrel_a", &"bucket_a", &"crate_b", &"wheel_a", &"bones_human", &"basket_a"], 15, 5.0, 24.0)
	_scatter([&"bush_thorn", &"bush_a", &"ivy_a"], 18, 8.0, 27.0, {reach = 140.0})


func _lighthouse() -> void:
	_b.put(&"lighthouse", 0.0, 0.0, 0.0, {reach = 3200.0})
	_b.put(&"woodpile", 5.8, 2.6, -1.2)
	_b.put(&"boat_broken", -7.5, 4.0, 1.9)
	_b.put(&"net_rack", 7.0, -4.0, 0.7)
	_b.put(&"bench_a", 1.8, 7.4, 0.0)
	_b.put(&"barrel_a", 5.2, 4.6)
	_scatter([&"boulder_a", &"slabs_a"], 5, 8.0, 13.0, {sizes = Vector2(0.4, 0.8), sink = 0.3})


## A shaft into the hillside, with everything the miners left at its mouth.
func _mine() -> void:
	_b.put(&"mine", 0.0, 0.0, 0.0, {sink = 0.05, reach = 1600.0})
	_b.put(&"headframe", 9.5, 21.0, 0.4, {reach = 1200.0})
	_b.put(&"spoil_heap", -9.0, 25.0, 0.5, {reach = 700.0})
	_b.put(&"spoil_heap", -5.0, 31.0, 2.0, {reach = 700.0})
	_b.put(&"ore_cart", 1.0, 25.4, E + 0.1)
	for q: Array in [[&"handcart", 5.2, 20.5, 0.7], [&"lamp_post", -3.6, 20.5, 1.2], [&"crate_a", 5.6, 18.4, 0.3], [&"tent_torn", 12.0, 29.0, -0.8], [&"campfire_cold", 9.0, 30.0, 0.0], [&"sawhorse", -5.5, 21.0, 0.3], [&"barrel_a", 4.6, 23.0, 0.0]]:
		_b.put(q[0], q[1], q[2], q[3])
	_scatter([&"boulder_a", &"slabs_a"], 6, 19.0, 24.0, {sizes = Vector2(0.4, 0.9), sink = 0.4})


func _lab_ruin() -> void:
	_b.put(&"lab_ruin", 0.0, 0.0, 0.0, {reach = 1200.0})
	_b.put(&"statue_broken", -4.0, 9.0, 0.3)
	_b.put(&"brazier", 3.0, 7.4)
	_b.put(&"tomb", 9.5, 4.0, 0.7)
	_scatter([&"toxic_a", &"mushroom_glow"], 14, 7.5, 12.0, {reach = 110.0})
	_scatter([&"ivy_a", &"bush_thorn"], 8, 7.0, 11.0, {reach = 140.0})


func _great_tree() -> void:
	_b.put(&"great_tree", 0.0, 0.0, 0.0, {reach = 2600.0})
	_scatter([&"mushroom_glow", &"foxglove_a", &"fern_b"], 22, 7.5, 14.0, {reach = 110.0})
	_b.put(&"standing_b", -5.0, 11.0, 0.4, {size = 0.7})
	_b.put(&"standing_b", 5.0, 11.0, -0.4, {size = 0.7})


func _nest() -> void:
	_b.put(&"nest_giant", 0.0, 0.0, 0.0, {reach = 700.0})
	_scatter([&"bones_a", &"bones_human"], 9, 5.5, 11.0)
	_b.put(&"wagon_broken", 9.0, 3.0, _f(0, 6))
	_scatter([&"boulder_a"], 4, 7.0, 12.0, {sizes = Vector2(0.5, 1.0), sink = 0.4})


## Glowing crystal growths around the largest one.
func _crystals() -> void:
	_b.put(&"crystal_c", 0.0, 0.0, 0.0, {reach = 1300.0})
	for i in 9:
		var a := i * TAU / 9.0 + _f(-0.25, 0.25)
		var d := _f(4.5, 13.0)
		_b.put(_any([&"crystal_a", &"crystal_b", &"crystal_b"]), cos(a) * d, sin(a) * d, _f(0, 6), {size = _f(0.6, 1.25), reach = 700.0})


func _aqueduct() -> void:
	for i in 6:
		_b.put(&"aqueduct" if i in [1, 2, 4] else &"aqueduct_broken", 0.0, -25.0 + i * 10.0, E if i < 3 else W, {reach = 1800.0, sink = 0.3})
	_scatter([&"slabs_a", &"column_fallen", &"ruin_wall_low"], 7, 6.0, 20.0, {sizes = Vector2(0.6, 1.0), sink = 0.2})
	_scatter([&"ivy_a", &"bush_a"], 12, 3.0, 22.0, {reach = 140.0})


## A jetty at a lake. The boat itself belongs to src/gameplay/boats.gd.
func _landing() -> void:
	_b.put(&"signpost", -3.0, -1.5, 0.3)
	_b.put(&"lamp_post", 2.6, 0.0, 2.2)
	_b.put(&"net_rack", -4.5, 2.5, 0.4)
	_b.put(&"barrel_a", 3.6, 1.6)
	_b.after(func() -> void:
		var z := 0.0
		while z < 30.0:
			var g := _b.ground(0.0, z)
			var level := _b.data.water_level_at(g.x, g.z, g.y)
			if level > g.y + 0.02:
				for i in 3:
					_b.put(&"dock", 0.0, z + 0.5 + i * 4.0, 0.0, {y = level + 0.25, reach = 500.0})
				return
			z += 1.0)
