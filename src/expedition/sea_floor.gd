class_name SeaFloor
extends RefCounted
## The bottom of the sea around an expedition land, and helpers to find spots on it.
## Going out from the shore: a shallow shelf (0 to -14 m, about 250 m wide), the break where it falls away, then the deep
## (-50 to -95 m). Canyons cut into the shelf, seamounts rise out of the deep, a few of them break the surface as islands.

const SHELF := 14.0                 ## Depth at the outer edge of the shelf.
const DEEP := 46.0                  ## From here on it counts as deep ocean.


## Height of the sea floor `d` metres out from the shoreline. Noise values are -1..1, `canyon` is ridged (1 = in the bed).
static func height(d: float, hill: float, roll: float, island: float, canyon: float, broad: float) -> float:
	var shelf := -minf(d * 0.058, SHELF) + minf(d * 0.02, 2.4) * hill
	var edge := 270.0 + 130.0 * broad                      # The shelf is wider in some places than in others.
	var fall := smoothstep(edge, edge + 260.0, d)
	var y := shelf - fall * 42.0 - clampf((d - edge - 260.0) * 0.032, 0.0, 34.0) + fall * (7.0 * hill + 3.0 * roll)
	# Canyons start on the shelf and run down into the deep.
	y -= smoothstep(0.72, 0.95, canyon) * 17.0 * smoothstep(120.0, 330.0, d) * (1.0 - fall * 0.45)
	# Reefs on the shelf, seamounts and islands further out.
	y += smoothstep(0.30, 0.55, roll) * 4.5 * smoothstep(50.0, 120.0, d) * (1.0 - fall)
	y += smoothstep(0.16, 0.56, island + 0.35 * broad - 0.12) * lerpf(26.0, 78.0, fall) * smoothstep(140.0, 380.0, d)
	return y


## Depth of the water at a point in metres, 0 on land.
static func depth_at(w: WorldData, x: float, z: float) -> float:
	return maxf(-w.height_at(x, z), 0.0)


## Spots on the sea floor between two depths, at least `spacing` apart, not steeper than `level` (normal.y).
## The same land and salt give the same list, so it can be used for wrecks, ruins and lairs alike.
static func spots(w: WorldData, salt: String, count: int, shallow: float, deep: float, spacing := 120.0, level := 0.85) -> Array[Vector3]:
	var out: Array[Vector3] = []
	if w.sea_dir == Vector2.ZERO:
		return out
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([w.world_seed, "sea", salt])
	for attempt in count * 260:
		if out.size() >= count:
			break
		var side := rng.randf_range(-1.0, 1.0) * w.land_radius * 1.25
		var far := w.shore_line + rng.randf_range(-0.1, 1.0) * (w.land_radius * 1.5 - w.shore_line)
		var p := w.sea_dir * far + w.sea_dir.orthogonal() * side
		if p.length() > w.land_radius * 1.5:
			continue
		var h := w.height_at(p.x, p.y)
		if -h < shallow or -h > deep or w.normal_at(p.x, p.y, 5.0).y < level or w.river_at(p.x, p.y).x < 40.0:
			continue
		if out.all(func(q: Vector3) -> bool: return Vector2(q.x, q.z).distance_to(p) >= spacing):
			out.append(Vector3(p.x, h, p.y))
	return out
