class_name Wayside
extends RefCounted
## Small finds that are not on the map: things left along the roads, and rocks in the sea. They tell travellers that somebody was here before.

const ROAD_FINDS := {milestone = 3, sign = 2, wreck = 3, rest = 2, camp = 2, fight = 2, wall = 3, fence = 3, cart = 2, grave = 2, gallows = 1}


## Deterministic list of {id, kind, x, z, rot, reach}.
static func plan(w: WorldData) -> Array[Dictionary]:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([w.world_seed, "wayside"])
	var out: Array[Dictionary] = []
	var bag: Array[String] = []
	for k: String in ROAD_FINDS:
		for i in ROAD_FINDS[k]:
			bag.append(k)
	for line in w.roads:
		var walked := 0.0
		var next := rng.randf_range(140.0, 260.0)
		for i in range(1, line.size()):
			var step := line[i] - line[i - 1]
			walked += step.length()
			if walked < next or step.length() < 0.01:
				continue
			walked = 0.0
			next = rng.randf_range(170.0, 340.0)
			var side := 1.0 if rng.randf() < 0.5 else -1.0
			var d := step.normalized()
			var p := line[i] + Vector2(-d.y, d.x) * side * rng.randf_range(5.0, 7.0)
			if _free(w, p, 120.0, out, 90.0) and w.river_at(p.x, p.y).x > 24.0 and w.lake_at(p.x, p.y) < 0 and w.normal_at(p.x, p.y, 3.0).y > 0.95:
				# Turned so that the front faces the road.
				out.append({id = "way_%d" % out.size(), kind = bag[rng.randi() % bag.size()], x = p.x, z = p.y, rot = atan2(d.y * side, -d.x * side), reach = 380.0})
	var stacks := 0
	for attempt in 3000:
		if stacks >= 16:
			break
		var p := Vector2(rng.randf_range(-3300.0, 3300.0), rng.randf_range(2300.0, 3700.0))
		var h := w.height_at(p.x, p.y)
		if h > -2.0 or h < -9.0 or w.biome_weight(p.x, p.y, WorldData.Biome.SWAMP) > 0.2 or not _free(w, p, 90.0, out, 240.0):
			continue
		out.append({id = "sea_%d" % stacks, kind = "stacks", x = p.x, z = p.y, rot = rng.randf() * TAU, reach = 1500.0})
		stacks += 1
	return out


static func _free(w: WorldData, p: Vector2, from_places: float, others: Array[Dictionary], spacing: float) -> bool:
	for q in w.pois:
		if Vector2(q.x, q.z).distance_to(p) < from_places:
			return false
	for q in w.bridges:
		if Vector2(q.x, q.z).distance_to(p) < 30.0:
			return false
	for q in others:
		if Vector2(q.x, q.z).distance_to(p) < spacing:
			return false
	return true


static func build(b: PlaceBuilder, kind: String) -> void:
	var r := b.rng
	var turn := func() -> float: return r.randf() * TAU
	match kind:
		"milestone":
			b.put(&"standing_c", 0, 0, 0.0, {size = 0.42, sink = 0.2, reach = 160.0})
		"sign":
			b.put(&"signpost", 0, 0, 0.0)
		"wreck":
			b.put(&"wagon_broken", 0, 0, turn.call())
			for i in 3:
				b.put([&"crate_b", &"barrel_a", &"sack_a", &"bones_human"][r.randi() % 4], r.randf_range(-3.5, 3.5), r.randf_range(-3.0, 2.0), turn.call())
		"rest":
			b.put(&"bench_a", 0, 0, 0.0)
			b.put(&"campfire_cold", 0.4, 1.7)
		"camp":
			b.put(&"tent_torn", -1.0, -1.6, r.randf_range(-0.5, 0.5))
			b.put(&"campfire_cold", 0.6, 1.0)
			b.put(&"bucket_a", 1.8, 0.4)
			b.put(&"log_b", -0.6, 2.4, PI * 0.5, {size = 0.5})
		"fight":
			b.put(&"arms_ground", 0, 0, turn.call())
			b.put(&"bones_human", 1.2, -0.8, turn.call())
			b.put(&"bones_human", -1.6, 0.9, turn.call())
			b.put(&"war_banner", -0.4, -2.0, 0.4)
		"wall", "fence":
			var spots := []
			for i in r.randi_range(3, 7):
				if r.randf() < 0.8:
					spots.append([(i - 3) * 3.15, 0.0, r.randf_range(-0.05, 0.05)])
			b.many(&"wall_broken" if kind == "wall" else &"fence_broken", spots, 200.0)
		"cart":
			b.put(&"handcart", 0, 0, turn.call())
			b.put(&"sack_a", 1.4, 0.5, turn.call())
			b.put(&"basket_a", -1.2, 0.8, turn.call())
		"grave":
			b.put(&"grave_c", 0, 0, 0.0)
			b.put(&"foxglove_a", 0.6, 0.5, 0.0, {reach = 80.0})
			b.put(&"wheel_a", -1.3, -0.4, 0.3, {tilt = Basis(Vector3(1, 0, 0), 0.3)})
		"gallows":
			b.put(&"gallows", 0, 0, 0.0)
			b.put(&"dead_b", 5.0, -4.0, turn.call(), {size = 0.8, reach = 1400.0})
		"stacks":
			var ids: Array[StringName] = [&"sea_stack_a", &"sea_stack_b", &"arch_rock", &"crag_b"]
			for i in r.randi_range(1, 4):
				b.put(ids[r.randi() % 4] if i > 0 else ids[r.randi() % 3], r.randf_range(-24, 24) * minf(i, 1), r.randf_range(-24, 24) * minf(i, 1), turn.call(), {size = r.randf_range(0.8, 1.7), sink = 1.2, reach = 2200.0})
