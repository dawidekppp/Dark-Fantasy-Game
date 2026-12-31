class_name Wayside
extends RefCounted
## Small finds that are not on the map: things left along the roads, and rocks in the sea. They tell travellers that somebody was here before.

const ROAD_FINDS := {milestone = 3, sign = 2, wreck = 3, rest = 2, camp = 2, fight = 2, wall = 3, fence = 3, cart = 2, grave = 2, gallows = 1}

## What can turn up away from the paths, by region. Written twice means twice as likely.
const WILD := {
	temperate = ["windfall", "windfall", "thicket", "thicket", "outcrop", "loggers", "kill", "ring", "bloom"],
	coast = ["stranded", "stranded", "stranded", "outcrop", "bloom", "kill", "ring", "thicket"],
	ancient = ["windfall", "columns", "columns", "giants", "ring", "statue", "bloom", "outcrop"],
	swamp = ["giants", "giants", "stranded", "windfall", "kill", "statue", "drowned"],
	dark = ["windfall", "windfall", "giants", "kill", "kill", "statue", "drowned", "ring"],
	mountain = ["outcrop", "outcrop", "cairn", "cairn", "diggings", "diggings", "kill", "ring"],
	frozen = ["ice", "ice", "ice", "cairn", "kill", "outcrop", "ring", "statue"],
	plains = ["bloom", "bloom", "ring", "cairn", "columns", "kill", "outcrop", "thicket", "diggings"],
	jungle = ["giants", "giants", "columns", "statue", "windfall", "bloom", "kill", "drowned"],
	peaks = ["ice", "ice", "cairn", "cairn", "outcrop", "diggings", "kill", "statue"],
	wasteland = ["hoodoos", "hoodoos", "hoodoos", "columns", "diggings", "kill", "outcrop", "cairn"],
}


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


## Corners worth a look, scattered over an expedition map away from its places. What stands there fits the region.
static func wild(w: WorldData, place: Dictionary, others: Array[Dictionary]) -> Array[Dictionary]:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([w.world_seed, "wild"])
	var out: Array[Dictionary] = []
	var kinds: Array = WILD.get(place.kind, WILD.temperate)
	var wrecks := float(Conditions.event_of(place).get("wrecks", 1.0))
	var want := roundi(70 * (0.8 + 0.2 * wrecks))
	var all: Array[Dictionary] = others.duplicate()
	for attempt in want * 40:
		if out.size() >= want:
			break
		var p := Vector2.from_angle(rng.randf() * TAU) * Regions.radius(int(place.tier)) * 1.15 * sqrt(rng.randf())
		var kind: String = kinds[rng.randi() % kinds.size()]
		if rng.randf() < 0.10 * wrecks:
			kind = ["wreck", "camp", "fight", "grave", "kill"][rng.randi() % 5]
		var h := w.height_at(p.x, p.y)
		var wet := kind == "stranded"
		if h < (0.2 if wet else 1.6) or (wet and h > 4.0) or w.rim_at(p.x, p.y) > -20.0 or w.river_at(p.x, p.y).x < 20.0 or w.lake_at(p.x, p.y) >= 0 or w.road_distance_at(p.x, p.y) < 9.0:
			continue
		if w.normal_at(p.x, p.y, 4.0).y < (0.8 if kind in ["outcrop", "cairn", "hoodoos"] else 0.92) or not _free(w, p, 48.0, all, 75.0):
			continue
		var e := {id = "wild_%d" % out.size(), kind = kind, x = p.x, z = p.y, rot = rng.randf() * TAU, reach = 700.0 if kind in ["outcrop", "hoodoos", "ring", "giants"] else 330.0}
		out.append(e)
		all.append(e)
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
		"windfall":   # A storm went through here.
			for i in r.randi_range(2, 4):
				b.put(&"fallen_tree" if i % 2 == 0 else &"log_a", (i - 1.5) * 3.4, r.randf_range(-2.0, 2.0), 0.4 + r.randf_range(-0.35, 0.35), {size = r.randf_range(0.8, 1.15), reach = 330.0})
			_ring(b, [&"branches_a", &"branches_b", &"stump_b", &"ivy_a"], 5, 2.0, 7.0)
			_ring(b, [&"mushroom_a", &"mushroom_b", &"fern_b"], 7, 1.0, 5.5)
		"thicket":
			_ring(b, [&"bush_berry", &"bush_rust", &"bush_thorn"], 9, 1.0, 6.5)
			_ring(b, [&"foxglove_a", &"daisy_a", &"fern_a"], 8, 1.0, 7.5)
		"bloom":
			_ring(b, [&"poppy_a", &"daisy_a", &"foxglove_a", &"heather_a"], 26, 0.4, 7.5)
			b.put(&"boulder_a", 0, 0, turn.call(), {sink = 0.3, size = 0.8})
		"outcrop":
			b.put(&"crag_b" if r.randf() < 0.5 else &"crag_a", 0, 0, turn.call(), {sink = 1.0, size = r.randf_range(0.7, 1.25), reach = 700.0})
			_ring(b, [&"boulder_a", &"rock_b", &"rock_c", &"slabs_a"], 6, 4.0, 10.0, 0.25)
			_ring(b, [&"pebbles_a", &"scrub_a"], 5, 3.0, 10.0)
		"loggers":
			_ring(b, [&"stump_a", &"stump_b"], 7, 3.0, 10.0)
			b.put(&"woodpile", -1.4, 0.4, turn.call())
			b.put(&"chopping", 1.5, 0.8, turn.call())
			b.put(&"log_a", 1.0, -3.0, turn.call())
			_ring(b, [&"branches_a", &"branches_b"], 5, 1.0, 7.0)
		"kill":
			_ring(b, [&"bones_a"], 3, 0.0, 2.4)
			_ring(b, [&"tracks_claw", &"tracks_paw"], 5, 1.0, 5.0)
			if r.randf() < 0.5:
				b.put(&"bones_human", 0.8, 1.2, turn.call())
				b.put(&"sack_a", -1.4, 0.6, turn.call())
		"ring":
			var n := r.randi_range(5, 8)
			for i in n:
				var a := i * TAU / n + r.randf_range(-0.12, 0.12)
				if r.randf() < 0.85:
					b.put([&"standing_b", &"standing_c", &"standing_d"][r.randi() % 3], cos(a) * 5.0, sin(a) * 5.0, -a, {size = r.randf_range(0.4, 0.75), sink = 0.3, reach = 500.0, tilt = Basis(Vector3(1, 0, 0), r.randf_range(-0.16, 0.16))})
			_ring(b, [&"heather_a", &"mushroom_red", &"pebbles_a"], 8, 0.5, 6.0)
		"giants":
			_ring(b, [&"mushroom_giant"], 4, 0.0, 6.0, 0.1)
			_ring(b, [&"mushroom_glow", &"mushroom_glow", &"roots_a", &"fern_b"], 9, 0.8, 7.0)
		"columns":
			b.put(&"column_fallen", 0, 0, turn.call(), {reach = 400.0})
			b.put(&"column_broken", 3.4, -2.0, turn.call(), {reach = 400.0})
			b.put(&"column_broken", -3.2, 2.6, turn.call(), {size = 0.85, reach = 400.0})
			b.put(&"slabs_a", 0.8, 3.2, turn.call())
			_ring(b, [&"ivy_a", &"pebbles_a", &"fern_a"], 6, 1.5, 6.0)
		"statue":
			b.put(&"statue_broken", 0, 0, 0.0, {reach = 400.0, tilt = Basis(Vector3(0, 0, 1), 0.08)})
			b.put(&"candle_lit" if r.randf() < 0.4 else &"bones_human", 0.6, 1.5, turn.call())
			_ring(b, [&"ivy_a", &"roots_a", &"mushroom_b"], 6, 1.2, 4.5)
		"stranded":
			b.put(&"boat_broken", 0, 0, turn.call(), {reach = 330.0})
			_ring(b, [&"driftwood_a", &"oar", &"barrel_a", &"crate_b"], 5, 2.4, 6.0)
		"drowned":
			_ring(b, [&"grave_a", &"grave_b", &"grave_c"], 6, 1.0, 6.0, 0.25)
			b.put(&"dead_a", 4.5, 1.0, turn.call(), {size = 0.7, reach = 500.0})
			_ring(b, [&"roots_a", &"toxic_a", &"reed_a"], 6, 1.0, 7.0)
		"cairn":
			b.put(&"boulder_a", 0, 0, turn.call(), {sink = 0.35})
			b.put(&"standing_c", 0.4, 0.2, turn.call(), {size = 0.6, sink = -0.5, reach = 400.0})
			_ring(b, [&"rock_a", &"pebbles_a", &"slabs_a"], 7, 0.9, 3.2)
		"diggings":
			b.put(&"spoil_heap", 0, 0, turn.call(), {size = 0.6, reach = 400.0})
			b.put(&"ore_cart", 3.6, 1.2, turn.call(), {tilt = Basis(Vector3(0, 0, 1), 0.5)})
			b.put(&"campfire_cold", -3.4, 2.2)
			_ring(b, [&"rock_a", &"rock_b", &"pebbles_a"], 6, 2.5, 6.0)
		"ice":
			_ring(b, [&"ice_a", &"ice_a", &"rock_snow_a"], 7, 0.0, 7.0, 0.2)
			if r.randf() < 0.35:
				b.put(&"crystal_a", 0, 0.6, turn.call(), {size = 0.6})
		"hoodoos":
			_ring(b, [&"hoodoo_a"], r.randi_range(3, 5), 0.0, 10.0, 0.5)
			_ring(b, [&"slabs_a", &"thorn_a", &"bones_a"], 5, 3.0, 11.0)
		"stacks":
			var ids: Array[StringName] = [&"sea_stack_a", &"sea_stack_b", &"arch_rock", &"crag_b"]
			for i in r.randi_range(1, 4):
				b.put(ids[r.randi() % 4] if i > 0 else ids[r.randi() % 3], r.randf_range(-24, 24) * minf(i, 1), r.randf_range(-24, 24) * minf(i, 1), turn.call(), {size = r.randf_range(0.8, 1.7), sink = 1.2, reach = 2200.0})


## Scatters n pieces between two distances, evenly turned around the middle so they do not stack up.
static func _ring(b: PlaceBuilder, ids: Array, n: int, from: float, to: float, sink := 0.05) -> void:
	for i in n:
		var a := i * TAU / n + b.rng.randf_range(-0.4, 0.4)
		var d := sqrt(b.rng.randf_range(from * from, to * to))
		b.put(StringName(ids[b.rng.randi() % ids.size()]), cos(a) * d, sin(a) * d, b.rng.randf() * TAU, {size = b.rng.randf_range(0.75, 1.2), sink = sink, reach = 260.0})
