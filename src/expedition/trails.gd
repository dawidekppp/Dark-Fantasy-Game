class_name Trails
extends RoadNetwork
## Old paths of an expedition map. They lead from the camp past some of the places; everything else has to be found.

const FOLLOWED := 6


func build() -> void:
	_prepare_grid()
	var home := Vector2(_w.settlement.x, _w.settlement.z)
	var ends: Array[Vector2] = [home]
	var open: Array[Dictionary] = _w.pois.filter(func(p: Dictionary) -> bool: return p.type in LINKED or p.type in ["ruin_house", "ruin_cabin", "temple", "ziggurat", "cloister", "old_fort", "barrow", "lost_expedition", "overgrown_shrine"])
	while not open.is_empty() and ends.size() <= FOLLOWED:
		var best := INF
		var pick := 0
		var from := home
		for i in open.size():
			for e in ends:
				var d := e.distance_to(Vector2(open[i].x, open[i].z))
				if d < best:
					best = d
					pick = i
					from = e
		var p: Dictionary = open.pop_at(pick)
		if best > 1400.0:
			break
		# A trail starts at the mouth of the camp, not under the tents.
		var start := from + (Vector2(sin(_w.settlement_rot), cos(_w.settlement_rot)) * 7.0 if from == home else Vector2.ZERO)
		if _connect(start, Vector2(p.x, p.z), false):
			ends.append(Vector2(p.x, p.z))
	_rasterise()
	_find_bridges()
