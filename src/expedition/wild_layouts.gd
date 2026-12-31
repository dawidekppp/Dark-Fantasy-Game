class_name WildLayouts
extends PlaceLayouts
## What stands at the places listed in WildPlaces. Ruins are put together from interchangeable pieces, so no two are the same.

const WALLS: Array[StringName] = [&"ruin_wall_arch", &"ruin_wall_low", &"ruin_wall_low", &"ruin_corner"]


static func knows(type: String) -> bool:
	return WildPlaces.KINDS.has(type)


func build(type: String) -> void:
	_b.lived_in = false
	call("_" + type)


## Things to trip over in every ruin: what people carried, and what grew over it.
func _litter(r0: float, r1: float, green: Array = [&"ivy_a", &"fern_a", &"bush_a"], n := 8) -> void:
	_scatter([&"bones_human", &"bucket_a", &"crate_b", &"barrel_a", &"basket_a", &"arms_ground"], n / 2, r0, r1)
	_scatter(green, n * 2, r0, r1, {reach = 130.0, sizes = Vector2(0.7, 1.3)})


## A piece of wall between two points, with gaps and fallen stones.
func _ruin_line(x0: float, z0: float, x1: float, z1: float, keep := 0.75, opt := {}) -> void:
	var d := Vector2(x1 - x0, z1 - z0)
	var n := maxi(1, roundi(d.length() / 4.6))
	for i in n:
		var p := Vector2(x0, z0) + d * (i + 0.5) / n
		if _r.randf() < keep:
			_b.put(_any(WALLS), p.x, p.y, -d.angle() + _f(-0.07, 0.07), opt)
		else:
			_b.put(&"slabs_a", p.x, p.y, _f(0, 6), {size = 0.6, sink = 0.2, reach = 300.0})


# ---------------------------------------------------------------- under the ground

func _barrow() -> void:
	_b.put(&"barrow", 0.0, 0.0, 0.0, {sink = 0.03, reach = 1500.0})
	for s: float in [-1.0, 1.0]:
		for i in 3:
			_b.put(_any([&"standing_a", &"standing_b", &"standing_c", &"standing_d"]), s * 3.6, 16.5 + i * 3.6, _f(0, 6), {size = _f(0.45, 0.8), sink = 0.3, reach = 500.0})
	_b.put(&"signpost", 5.6, 24.0, 0.4)
	_scatter([&"heather_a", &"daisy_a", &"tallgrass_a"], 22, 14.0, 20.0, {reach = 110.0})
	_scatter([&"boulder_a", &"grave_c"], 5, 15.0, 20.0, {sizes = Vector2(0.5, 0.9), sink = 0.2})


func _cavern() -> void:
	_b.put(&"cavern", 0.0, 0.0, 0.0, {sink = 0.05, reach = 1700.0, lived_in = true})
	_b.put(&"handcart", 5.4, 21.5, 0.7)
	_b.put(&"campfire_cold", 3.2, 23.0)
	_b.put(&"signpost", -4.6, 22.5, -0.3)
	_scatter([&"boulder_a", &"slabs_a", &"crag_b"], 7, 18.5, 23.0, {sizes = Vector2(0.4, 0.9), sink = 0.4})
	_scatter([&"fern_b", &"ivy_a", &"mushroom_glow"], 14, 17.5, 22.0, {reach = 120.0})


# ---------------------------------------------------------------- people were here

func _old_fort() -> void:
	var n := 11
	for i in range(1, n):   # Side 0 stays open for the gate.
		var a := i * TAU / n + E
		var id: StringName = &"castle_wall_broken" if _r.randf() < 0.6 else &"castle_wall"
		if _r.randf() < 0.86:
			_b.put(id, cos(a) * 17.6, sin(a) * 17.6, atan2(cos(a), sin(a)), {reach = 1400.0, sink = _f(0.0, 0.7)})
		else:
			_b.put(&"spoil_heap", cos(a) * 17.6, sin(a) * 17.6, _f(0, 6), {size = 0.8, reach = 400.0})
	for s: float in [-1.0, 1.0]:
		_b.put(&"castle_tower", s * 5.6, 18.4, _f(0, 6), {size = 0.8})
		_b.put(&"stake_wall", s * 9.5, 24.0, s * 0.3)
	_b.put(&"tower_ruin" if _r.randf() < 0.5 else &"watchtower", -4.0, -7.0, _f(-0.3, 0.3))
	for q: Array in [[&"tent_torn", 7.0, -4.0, -0.8], [&"tent_torn", 8.5, 3.0, -1.4], [&"weapon_rack", 4.2, -9.6, 0.0], [&"anvil", -9.4, 2.2, 0.5], [&"quench", -10.4, 3.4, 0.0], [&"campfire_cold", 2.0, 3.0, 0.0], [&"cauldron_tripod", 2.0, 3.0, 0.0], [&"well", -5.4, 7.6, 0.3], [&"wagon_broken", 4.8, 10.6, 1.9], [&"war_banner", 1.4, 15.6, 0.2], [&"gallows", -11.0, -4.0, 1.2]]:
		_b.put(q[0], q[1], q[2], q[3] + _f(-0.1, 0.1))
	for i in 5:
		_b.put(&"grave_c", 9.6 - i * 1.7, -12.4, _f(-0.15, 0.15))
	_litter(6.0, 15.0, [&"bush_thorn", &"ivy_a", &"tallgrass_a"], 12)


func _lost_expedition() -> void:
	_b.put(&"tent_a", -4.4, -3.4, 0.7)
	_b.put(&"tent_torn", 1.0, -5.6, 0.0)
	_b.put(&"tent_torn" if _r.randf() < 0.6 else &"tent_a", 5.6, -2.6, -0.9)
	_b.put(&"campfire_cold", 0.4, 0.4)
	_b.put(&"cauldron_tripod", 0.4, 0.4)
	_b.put(&"wagon_broken" if _r.randf() < 0.6 else &"wagon", -7.0, 4.4, _f(0, 6))
	_b.put(&"table_a", 3.0, -0.8, 0.4)
	_b.put(&"books", 3.0, -0.8, 1.0, {up = 0.78})
	for q: Array in [[&"stool_a", 3.4, 0.6, 0.0], [&"crate_a", -2.2, -5.2, 0.4], [&"crate_a", -1.4, -5.9, 0.9], [&"crate_b", -2.0, -4.0, 0.2], [&"barrel_a", 7.6, 0.6, 0.0], [&"sack_a", 6.8, 1.4, 1.0], [&"lamp_post", 2.4, 4.6, 2.2], [&"handcart", -3.6, 6.0, 2.2]]:
		_b.put(q[0], q[1], q[2], q[3])
	for i in _r.randi_range(1, 3):
		_b.put(&"grave_c", 8.6 + i * 1.7, 5.0, 0.4 + _f(-0.2, 0.2))
	_litter(4.0, 10.0, [&"fern_a", &"branches_a", &"tallgrass_a"], 6)


func _broken_bridge() -> void:
	_b.put(&"bridge_ruin", 0.0, 6.0, 0.0, {reach = 1500.0})
	_b.put(&"bridge_ruin", 0.0, -8.5, S, {reach = 1500.0})
	_b.put(&"wagon_broken", 1.6, -1.4, 0.8, {tilt = Basis(Vector3(0, 0, 1), 0.5)})
	_b.put(&"bones_human", -1.4, -0.4, 0.6)
	_b.put(&"house_burned" if _r.randf() < 0.5 else &"cabin_ruin", 9.5, 19.0, -0.7, {reach = 900.0})
	_b.put(&"signpost", -3.8, 21.5, 0.3)
	_scatter([&"slabs_a", &"boulder_a"], 9, 3.0, 7.0, {sizes = Vector2(0.4, 0.8), sink = 0.3})
	_scatter([&"ivy_a", &"reed_a", &"fern_a"], 16, 4.0, 18.0, {reach = 130.0})


# ---------------------------------------------------------------- temples

func _ziggurat() -> void:
	_b.put(&"ziggurat", 0.0, 0.0, 0.0, {reach = 3000.0, sink = 0.05})
	for i in 4:
		for s: float in [-1.0, 1.0]:
			_b.put(&"obelisk" if i % 2 == 0 else &"column_broken", s * 5.0, 19.0 + i * 3.4, 0.0, {size = _f(0.6, 0.8), sink = _f(0.0, 0.6), reach = 700.0})
	_b.put(&"vine_idol", -17.8, 13.0, -0.7, {size = 0.8, reach = 900.0})
	_scatter([&"bigleaf_a", &"treefern_a", &"roots_a"], 26, 18.5, 27.0, {reach = 240.0, sizes = Vector2(0.7, 1.3)})
	_litter(18.0, 25.0, [&"ivy_a", &"fern_b"], 10)


func _overgrown_shrine() -> void:
	_b.put(&"vine_idol", 0.0, -3.0, 0.0, {reach = 1000.0, lived_in = true})
	_b.put(&"altar", 0.0, 1.8, 0.0)
	_b.put(&"candelabra", -1.6, 1.6, 0.0)
	_b.put(&"brazier", 2.2, 2.2)
	_ruin_line(-8.0, -5.0, -8.0, 6.0)
	_ruin_line(8.0, 6.0, 8.0, -5.0)
	_b.put(&"paving", 0.0, 4.0)
	_b.put(&"column_broken", -4.0, 5.4)
	_b.put(&"column_fallen", 4.2, 6.0, _f(0, 6))
	_b.put(&"roots_a", -3.4, 0.8, _f(0, 6), {size = 1.4})
	_litter(5.0, 12.0, [&"ivy_a", &"fern_b", &"mushroom_glow", &"foxglove_a"], 10)


## A cloister round a square garden, and the west front of the church beside it.
func _cloister() -> void:
	var c := Vector2(-8.0, 0.0)
	for k in 4:
		var yaw := k * E
		var way := Vector2(sin(yaw), cos(yaw))     # From the walk to the garden.
		var along := Vector2(way.y, -way.x)
		for s: float in [-1.0, 1.0]:
			var p := c - way * 11.2 + along * s * 4.6
			if k == 2 and s > 0.0 or _r.randf() < 0.1:   # The way in.
				_b.put(&"slabs_a", p.x, p.y, _f(0, 6), {size = 0.7, sink = 0.2})
				continue
			_b.put(&"arcade", p.x, p.y, yaw, {reach = 1300.0})
	_b.put(&"abbey_front", 13.0, 5.0, 0.0, {reach = 1800.0})
	_b.put(&"well", c.x, c.y, 0.4)
	for i in 4:
		var a := i * E + PI * 0.25
		_b.put(&"bed_soil", c.x + cos(a) * 4.6, c.y + sin(a) * 4.6, i * E)
		_b.put(_any([&"foxglove_a", &"bush_berry", &"heather_a", &"thorn_a"]), c.x + cos(a) * 4.6, c.y + sin(a) * 4.6, _f(0, 6), {size = 0.6})
	_ruin_line(5.0, -14.0, 21.0, -14.0, 0.6)
	_ruin_line(21.0, -13.0, 21.0, 4.0, 0.6)
	for i in 8:
		_b.put(_any([&"grave_a", &"grave_b", &"grave_c"]), 8.0 + (i % 4) * 3.0, 14.0 + (i / 4) * 3.6, _f(-0.2, 0.2))
	_b.put(&"statue_broken", -8.0, 16.0, 0.0)
	_litter(6.0, 22.0, [&"ivy_a", &"bush_thorn", &"tallgrass_a"], 14)


func _sunken_ruin() -> void:
	for i in 5:
		for s: float in [-1.0, 1.0]:
			var tilt := Basis(Vector3(_f(-1, 1), 0, _f(-1, 1)).normalized(), _f(0.05, 0.3))
			_b.put(_any([&"column_a", &"column_a", &"column_broken"]), s * 5.0 + _f(-0.4, 0.4), -9.0 + i * 4.6, _f(0, 6), {sink = _f(0.6, 2.4), tilt = tilt, reach = 700.0})
	_b.put(&"ruin_gate", 0.0, 13.0, 0.0, {sink = 1.1})
	_b.put(&"dolmen", 0.0, -9.5, 0.0, {sink = 0.4})
	_b.put(&"sarcophagus", 0.0, -5.0, 0.1, {tilt = Basis(Vector3(0, 0, 1), 0.18), sink = 0.15})
	_b.put(&"statue_a", -7.6, 8.0, 0.6, {sink = 1.0, tilt = Basis(Vector3(0, 0, 1), 0.3)})
	_ruin_line(-9.0, -12.0, 9.0, -12.0, 0.8, {sink = 0.9})
	_ruin_line(-10.5, 8.0, -10.5, -10.0, 0.7, {sink = 0.7})
	_ruin_line(10.5, -10.0, 10.5, 8.0, 0.7, {sink = 1.2})
	_b.put(&"boat_broken", 7.6, 14.0, _f(0, 6))
	_scatter([&"reed_a", &"toxic_a", &"mushroom_glow", &"ivy_a"], 26, 4.0, 17.0, {reach = 130.0})


# ---------------------------------------------------------------- hidden and rare

func _hidden_glen() -> void:
	var ring: Array[StringName] = [&"birch_a", &"birch_b", &"birch_a", &"beech_a"]
	for i in 15:
		var a := i * TAU / 15.0 + _f(-0.1, 0.1)
		if absf(angle_difference(a, E)) > 0.35:
			_b.put(_any(ring), cos(a) * _f(17.0, 21.0), sin(a) * _f(17.0, 21.0), _f(0, 6), {size = _f(0.7, 1.0), reach = 1400.0})
	_b.put(&"standing_c", 0.0, -4.0, 0.2, {size = 1.1, sink = 0.3})
	_b.put(&"bench_a", 2.6, -1.4, -0.7)
	_b.put(&"beehive", -6.4, -5.0, 0.5)
	_scatter([&"daisy_a", &"poppy_a", &"foxglove_a", &"heather_a"], 70, 2.0, 14.0, {reach = 130.0, sizes = Vector2(0.8, 1.3)})
	_scatter([&"tracks_hoof", &"tracks_paw"], 5, 3.0, 11.0)
	_scatter([&"bush_berry", &"boulder_a"], 7, 11.0, 16.0)


func _cache() -> void:
	_b.put(&"dug_earth", 0.0, 0.0, 0.0, {reach = 160.0})
	_b.put(&"standing_c", -1.9, -0.8, 0.4, {size = 0.35, sink = 0.15, reach = 160.0})


func _crater() -> void:
	_b.put(&"crater_rim", 0.0, 0.0, 0.0, {sink = 0.1, reach = 900.0})
	_b.put(&"star_stone", 0.0, 0.0, _f(0, 6), {sink = 0.25, reach = 900.0, lived_in = true})
	for i in 9:   # Trunks thrown outwards by the blow.
		var a := i * TAU / 9.0 + _f(-0.2, 0.2)
		_b.put(&"log_a", cos(a) * 14.0, sin(a) * 14.0, -a + E + _f(-0.25, 0.25), {size = _f(0.8, 1.2), reach = 400.0})
	_b.after(func() -> void:
		var s := Effects.chimney_smoke()
		s.position = _b.ground(0, 0) + Vector3(0, 0.6, 0)
		_b.root.add_child(s))


func _moonwell() -> void:
	_b.put(&"moonwell", 0.0, 0.0, 0.0, {reach = 900.0, lived_in = true})
	_scatter([&"foxglove_a", &"mushroom_glow", &"fern_a"], 24, 6.5, 12.0, {reach = 130.0})
	_b.put(&"willow_a", -11.0, -7.0, _f(0, 6), {size = 0.85})
	_b.put(&"bench_a", 5.8, 4.6, -2.2)


func _bloom() -> void:
	_scatter([&"poppy_a", &"foxglove_a", &"daisy_a", &"heather_a"], 150, 0.6, 21.0, {reach = 170.0, sizes = Vector2(0.9, 1.7)})
	_scatter([&"mushroom_glow"], 34, 1.6, 17.0, {reach = 170.0, sizes = Vector2(0.8, 2.0)})
	_b.put(&"boulder_a", 0.0, 0.0, _f(0, 6), {sink = 0.4, size = 1.3})
	for i in 6:   # The whole meadow shines at night.
		var a := i * TAU / 6.0
		var d := 3.0 if i % 2 == 0 else 11.0
		_b.after(func() -> void:
			var l := OmniLight3D.new()
			l.light_color = Color(0.45, 0.75, 1.0)
			l.light_energy = 1.1
			l.omni_range = 9.0
			l.distance_fade_enabled = true
			l.distance_fade_begin = 70.0
			l.position = _b.ground(cos(a) * d, sin(a) * d) + Vector3(0, 1.3, 0)
			_b.root.add_child(l))


func _motherlode() -> void:
	_b.put(&"crag_b", 0.0, -6.4, _f(-0.4, 0.4), {size = 1.3, sink = 1.0, reach = 900.0})
	_b.put(&"crag_a", 6.0, -3.0, _f(0, 6), {size = 0.9, sink = 1.2, reach = 900.0})
	_b.put(&"ore_cart", -4.4, 2.2, 0.5)
	_b.put(&"tent_torn", -7.0, 6.0, 0.9)
	_scatter([&"boulder_a", &"slabs_a", &"rock_b"], 8, 5.0, 10.0, {sizes = Vector2(0.4, 0.9), sink = 0.3})


func _steam_vents() -> void:
	for i in 5:
		var a := i * TAU / 5.0 + _f(-0.3, 0.3)
		var d := 0.0 if i == 0 else _f(5.0, 9.0)
		_b.put(&"vent", cos(a) * d, sin(a) * d, _f(0, 6), {size = _f(0.7, 1.25), reach = 500.0})
		_b.after(func() -> void:
			var s := Effects.chimney_smoke()
			s.position = _b.ground(cos(a) * d, sin(a) * d) + Vector3(0, 0.7, 0)
			_b.root.add_child(s))
	_scatter([&"slabs_a", &"rock_c", &"dead_b"], 9, 9.0, 14.0, {sizes = Vector2(0.4, 0.8), sink = 0.2})
