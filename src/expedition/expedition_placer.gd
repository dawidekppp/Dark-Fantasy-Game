class_name ExpeditionPlacer
extends PoiPlacer
## Puts the arrival camp near the edge of an expedition map and fills the country with places and deposits.
## Everything it places can be reached on foot from the camp.

const EXTRA_PADS := {lode = Vector2(1, 5)}
const STEP := 16.0
const CLIMB := 0.78                 ## Steepest average rise between two cells that still counts as a way.
## Who lives where. Night species only show up after dark.
const OWNERS := {barrow = &"hollow", cavern = &"bear", old_fort = &"wolf", ziggurat = &"spider", cloister = &"hollow", sunken_ruin = &"fenmaw", lost_expedition = &"wolf", overgrown_shrine = &"spider", cave_rock = &"bear", cave_ice = &"hoarback", nest = &"", castle = &"hollow", lab_ruin = &"hollow", lost_village = &"wolf", temple = &"hollow", mine = &"wolf", great_tree = &"wolf", ruin_tower = &"rat", graveyard = &"hollow", ruin_house = &"rat", ruin_cabin = &"rat", aqueduct = &"rat"}

var _place: Dictionary
var _types := WildPlaces.types()
var _def: Dictionary
var _event: Dictionary
var _tier := 1
var _radius := 1000.0
var _sea := Vector2.ZERO
var _n := 0                         ## Cells per side of the walking grid.
var _x0 := 0.0
var _h := PackedFloat32Array()
var _way := PackedInt32Array()      ## Steps from the camp, -1 = cannot be reached.


func _init(w: WorldData, place: Dictionary, radius: float, sea: Vector2) -> void:
	super(w)
	_place = place
	_def = Conditions.shaped(place)
	_event = Conditions.event_of(place)
	_tier = int(place.tier)
	_radius = radius
	_sea = sea


func place() -> void:
	_n = int(_radius * 1.4 / STEP) * 2 + 1
	_x0 = -(_n / 2) * STEP
	_h = _w.fill_heights(_x0, _x0, STEP, _n)
	_camp()
	_heart()
	for type: String in _def.places:
		var span: Array = _def.places[type]
		var n := _rng.randi_range(int(span[0]), int(span[1])) + (1 if _tier > 1 and int(span[1]) > 1 else 0)
		var names: Array = _types[type][4].duplicate()
		for i in n:
			_try(type, "%s_%d" % [type, i], names)
	_wonders()
	_deposits()


# ---------------------------------------------------------------- the camp

func _camp() -> void:
	var spots: Array[Vector3] = []   # x, z, score
	for k in 1400:
		var p := Vector2.from_angle(_rng.randf() * TAU) * _radius * _rng.randf_range(0.5, 1.2)
		var rim := _w.rim_at(p.x, p.y)
		if rim > -70.0 or rim < -420.0:
			continue
		var h := _w.height_at(p.x, p.y)
		if h < 1.2 or _w.lake_at(p.x, p.y) >= 0 or _w.river_at(p.x, p.y).x < 45.0:
			continue
		spots.append(Vector3(p.x, p.y, _spread(p.x, p.y, 18.0) + _spread(p.x, p.y, 40.0) * 0.4 + absf(rim + 160.0) * 0.012))
	spots.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.z < b.z)
	if spots.is_empty():
		spots.append(Vector3(-_sea.x * _radius * 0.3, -_sea.y * _radius * 0.3, 0))
	var best := Vector3.ZERO
	var most := -1
	for i in range(0, mini(spots.size(), 60), 5):
		var got := _flood(Vector2(spots[i].x, spots[i].y))
		if got > most:
			most = got
			best = spots[i]
		if got > _n * _n * 0.22:
			break
	_flood(Vector2(best.x, best.y))
	var into := Vector2(-best.x, -best.y)
	_w.settlement = Vector3(best.x, maxf(_w.height_at(best.x, best.y), 1.6), best.y)
	_w.settlement_rot = atan2(into.x, into.y)   # Local +Z looks into the country.
	_w.pois.append({id = "arrival", type = "arrival", name = "The camp", x = best.x, z = best.y, rot = _w.settlement_rot})


## Marks every cell a walker can get to. Returns how many there are.
func _flood(from: Vector2) -> int:
	_way = PackedInt32Array()
	_way.resize(_n * _n)
	_way.fill(-1)
	var s := _index(from.x, from.y)
	if s < 0:
		return 0
	_way[s] = 0
	var open := PackedInt32Array([s])
	var k := 0
	var count := 0
	while k < open.size():
		var i := open[k]
		k += 1
		var x := i % _n
		var z := i / _n
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var qx := x + d.x
			var qz := z + d.y
			if qx < 0 or qz < 0 or qx >= _n or qz >= _n:
				continue
			var q := qz * _n + qx
			if _way[q] >= 0 or _h[q] < -1.0 or absf(_h[q] - _h[i]) > STEP * CLIMB:
				continue
			if _w.rim_at(_x0 + qx * STEP, _x0 + qz * STEP) > -10.0:
				continue
			_way[q] = _way[i] + 1
			open.append(q)
			count += 1
	return count


func _index(x: float, z: float) -> int:
	var i := roundi((x - _x0) / STEP)
	var j := roundi((z - _x0) / STEP)
	return j * _n + i if i >= 0 and j >= 0 and i < _n and j < _n else -1


func steps_to(x: float, z: float) -> int:
	var i := _index(x, z)
	return _way[i] if i >= 0 else -1


# ---------------------------------------------------------------- places

## The great place at the far end. It has an owner and the best chests.
func _heart() -> void:
	var kinds: Array = _def.heart.duplicate()
	var far := 0
	for v in _way:
		far = maxi(far, v)
	for i in range(kinds.size() - 1, 0, -1):
		var j := _rng.randi_range(0, i)
		var k: String = kinds[i]
		kinds[i] = kinds[j]
		kinds[j] = k
	for type: String in kinds:   # A castle or a village needs a lot of level ground: look closer to the camp before settling for something small.
		for share: float in [0.55, 0.3]:
			var p := _try(type, "heart", _types[type][4].duplicate(), int(far * share))
			if p.is_empty():
				continue
			p.heart = true
			p.den_count = _tier
			p.extra = 1 + _tier
			if not p.has("den"):
				_give_owner(p, true)
			p.den_day = {"swamp": "fenmaw", "frozen": "hoarback", "wasteland": "ashback", "temperate": "wolf", "coast": "crab", "plains": "boar", "peaks": "hoarback", "jungle": "spider"}.get(_place.kind, "bear")
			return


func _give_owner(p: Dictionary, always: bool) -> void:
	var who: StringName = OWNERS.get(p.type, &"wolf" if always else &"")
	if p.type == "nest" or (always and Regions.of(_place.kind).danger >= 4):
		who = {"frozen": &"hoarback", "peaks": &"hoarback", "swamp": &"fenmaw"}.get(_place.kind, &"ashback" if _place.kind == "wasteland" else &"bear")
	if type_is_secret(p.type):
		return
	if _place.kind == "swamp" and who in [&"wolf", &"bear"]:
		who = &"fenmaw"
	if _place.kind == "dark" and who == &"wolf" and _rng.randf() < 0.5:
		who = &"spider"
	if _place.kind == "coast" or who == &"":
		return
	if always or _rng.randf() < 0.3 + 0.15 * Regions.danger(_place.kind, _tier):
		p.den = String(who)


func type_is_secret(type: String) -> bool:
	return type in WildPlaces.SECRET


## Places one site. `least` = walking steps from the camp. Returns the entry, or nothing when the land has no room.
func _try(type: String, id: String, names: Array, least := 14) -> Dictionary:
	var def: Array = _types[type]
	for attempt in 1500:
		var p := Vector2.from_angle(_rng.randf() * TAU) * _radius * 1.2 * sqrt(_rng.randf())
		if type == "landing":
			if _w.lakes.is_empty():
				return {}
			var l: Dictionary = _w.lakes[_rng.randi() % _w.lakes.size()]
			var way := Vector2.from_angle(_rng.randf() * TAU)
			p = Vector2(l.cx, l.cz)
			for i in 160:
				if _w.lake_at(p.x, p.y) < 0 and i > 4:
					break
				p += way * 6.0
			p += way * 5.0
		var steps := steps_to(p.x, p.y)
		if steps < least or _w.rim_at(p.x, p.y) > -55.0 or _w.lake_at(p.x, p.y) >= 0 or _w.river_at(p.x, p.y).x < 34.0:
			continue
		var h := _w.height_at(p.x, p.y)
		var to_sea := _w.height_at(p.x + _sea.x * 90.0, p.y + _sea.y * 90.0)
		match type:
			"shipwreck":
				if h < 0.2 or h > 1.6:
					continue
			"cave_sea":
				if h < 1.4 or h > 4.0 or to_sea > 0.0:
					continue
			"swamp_hut":
				if h < -0.5 or h > 1.2:
					continue
			"hamlet":
				if h < 3.0 or h > 13.0 or to_sea > 1.0 or _spread(p.x, p.y, 26.0) > 3.0:
					continue
			"lighthouse":
				if h < 3.0 or h > 45.0 or minf(to_sea, _w.height_at(p.x + _sea.x * 160.0, p.y + _sea.y * 160.0)) > -0.3:
					continue
			"landing":
				if h < 1.0 or _lake_side(p.x, p.y, h) == Vector2.ZERO:
					continue
			_:
				if h < (0.3 if _place.kind == "swamp" else 2.6):
					continue
		# After many attempts a slope will do: the ground is levelled anyway.
		if _w.normal_at(p.x, p.y, 7.0).y < float(def[2]) - (0.0 if attempt < 700 else 0.035) or not _apart(p, type, attempt):
			continue
		var rot := _rng.randf() * TAU
		if type == "landing":
			var to := _lake_side(p.x, p.y, h)
			rot = atan2(to.x, to.y)
		elif type in ["hamlet", "lighthouse"]:
			rot = atan2(_sea.x, _sea.y)
		elif type.begins_with("cave") or type in ["mine", "barrow", "lost_expedition"]:
			var fall := _w.normal_at(p.x, p.y, 14.0)
			rot = atan2(fall.x, fall.z)
		var pick := _rng.randi() % names.size()
		var poi := {id = id, type = type, name = names[pick], x = p.x, z = p.y, rot = rot}
		if names.size() > 1:
			names.remove_at(pick)
		_give_owner(poi, false)
		_w.pois.append(poi)
		return poi
	return {}


func _apart(p: Vector2, type: String, attempt: int) -> bool:
	for q in _w.pois:
		var need := 170.0 if q.type != type else 330.0
		if q.id == "arrival":
			need = 200.0
		elif q.type == "lode" or type == "lode":
			need = 75.0 if q.type != type else 110.0
		need += WildPlaces.clearing(q.type) * 0.5
		if attempt > 900:
			need *= 0.8
		if Vector2(q.x - p.x, q.z - p.y).length_squared() < need * need:
			return false
	return true


## Hidden caches on every map, and with luck something nobody will believe at home.
func _wonders() -> void:
	for i in 2 + (1 if _tier > 1 else 0):
		_try("cache", "cache_%d" % i, ["Something buried"], 18)
	for type in Wonders.chosen(_place):
		var p := _try(type, type, _types[type][4].duplicate(), 24)
		if not p.is_empty():
			p.merge(Wonders.goods(type, _place, _rng))
			p.erase("den")


# ---------------------------------------------------------------- deposits

## Rich spots of one resource. Every kind the region has turns up at least once.
func _deposits() -> void:
	var list: Array = _def.deposits
	var want := 15 + _tier * 4
	for i in want:
		var d: Array = list[i % list.size()] if i < list.size() else list[_rng.randi() % list.size()]
		for attempt in 600:
			var p := Vector2.from_angle(_rng.randf() * TAU) * _radius * 1.2 * sqrt(_rng.randf())
			var h := _w.height_at(p.x, p.y)
			if steps_to(p.x, p.y) < 9 or h < (0.35 if d[1] in ["mussels", "seashell", "driftwood", "fenroot", "reed_bundle", "bogcap", "clay", "nightbell"] else 2.0) or _w.lake_at(p.x, p.y) >= 0 or _w.river_at(p.x, p.y).x < 14.0:
				continue
			if d[1] in ["mussels", "seashell", "driftwood"] and h > 3.0 and attempt < 450:
				continue
			if _w.normal_at(p.x, p.y, 4.0).y < 0.86 or not _apart(p, "lode", attempt):
				continue
			_w.pois.append({id = "lode_%d" % i, type = "lode", name = d[0], x = p.x, z = p.y, rot = _rng.randf() * TAU, item = d[1], pieces = [int(d[2][0]), int(d[2][1])], amount = roundi((int(d[3]) + _tier - 1) * Conditions.gather(_event, StringName(d[1]))), models = d[4]})
			break
