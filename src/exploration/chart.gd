class_name Chart
extends Node
## What the player knows about the land beyond what they walked over: places heard of, own marks, the place they
## are heading for, and views from high ground.

signal changed

const VIEW_TYPES := {watchtower = 1000.0, lighthouse = 1600.0, castle = 1100.0, ruin_tower = 750.0}   ## Type -> how far one sees.
const VIEW_HEIGHT := {watchtower = 5.0, lighthouse = 10.0, castle = 6.0, ruin_tower = 3.0}
const MAX_PINS := 24

var game: Gameplay
var heard: Dictionary[String, bool] = {}     ## Places known by name but not visited.
var viewed: Dictionary[String, bool] = {}    ## Lookouts already used.
var pins: Array[Dictionary] = []             ## {x, z}
var target := {}                             ## {place = id} or {x, z}
var asked_on := -1                           ## Day on which villagers last told something new.
var _timer := 0.0


func setup(g: Gameplay) -> void:
	game = g
	g.world.places.discovered.connect(_on_found)


func place(id: String) -> Dictionary:
	for p in game.world.data.pois:
		if p.id == id:
			return p
	return {}


func is_found(id: String) -> bool:
	return game.world.places.found.has(id)


func knows(id: String) -> bool:
	return heard.has(id) or is_found(id)


func hear(id: String) -> void:
	if not knows(id):
		heard[id] = true
		changed.emit()


## The closest places the player has not heard of yet.
func unknown_near(from: Vector2, count: int, reach := 99999.0) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for p in game.world.data.pois:
		if not p.type in WildPlaces.SECRET and not knows(p.id) and Vector2(p.x, p.z).distance_to(from) < reach:
			out.append(p)
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return Vector2(a.x, a.z).distance_squared_to(from) < Vector2(b.x, b.z).distance_squared_to(from))
	return out.slice(0, count)


## Somebody tells about a place. Returns the sentence, or "" when they know nothing new.
func rumour(from: Vector2, skip := 0) -> String:
	var list := unknown_near(from, 1 + skip, 4000.0)
	if list.is_empty():
		return ""
	var p := list[-1]
	hear(p.id)
	return "There is a place called %s, %s to the %s. It is on your map now." % [p.name, PlaceInfo.distance_text(Vector2(p.x, p.z).distance_to(from)), PlaceInfo.bearing(from, Vector2(p.x, p.z))]


func track_place(id: String) -> void:
	target = {} if target.get("place", "") == id else {place = id}
	changed.emit()


func track_point(x: float, z: float) -> void:
	target = {x = x, z = z}
	changed.emit()


func add_pin(x: float, z: float) -> void:
	if pins.size() >= MAX_PINS:
		pins.pop_front()
	pins.append({x = x, z = z})
	changed.emit()


func remove_pin(i: int) -> void:
	if target.has("x") and is_equal_approx(target.x, pins[i].x) and is_equal_approx(target.z, pins[i].z):
		target = {}
	pins.remove_at(i)
	changed.emit()


## Where the player is heading, or INF.
func goal() -> Vector2:
	if target.has("place"):
		var p := place(target.place)
		return Vector2(p.x, p.z) if not p.is_empty() else Vector2.INF
	return Vector2(target.x, target.z) if target.has("x") else Vector2.INF


func goal_name() -> String:
	return place(target.place).get("name", "") if target.has("place") else "Your mark"


func _on_found(p: Dictionary) -> void:
	heard.erase(p.id)
	if target.get("place", "") == p.id:
		target = {}
	changed.emit()


func _process(delta: float) -> void:
	_timer -= delta
	if game == null or _timer > 0.0 or not game.world.ready_to_play:
		return
	_timer = 0.5
	var pos := game.world.player.global_position
	if target.has("x") and Vector2(target.x, target.z).distance_to(Vector2(pos.x, pos.z)) < 15.0:
		target = {}
		game.world.hud.toast("You have reached your mark.")
		changed.emit()
	if not game.world.player.is_on_floor():
		return
	for p in game.world.data.pois:
		if VIEW_TYPES.has(p.type) and not viewed.has(p.id) and Vector2(p.x - pos.x, p.z - pos.z).length() < 16.0 and pos.y > game.world.data.height_at(p.x, p.z) + VIEW_HEIGHT[p.type]:
			look_around(p)


## The view from a tower: the map fills in and everything in sight gets a mark.
func look_around(p: Dictionary) -> void:
	viewed[p.id] = true
	var reach: float = VIEW_TYPES[p.type]
	game.world.world_map.reveal_around(Vector2(p.x, p.z), reach)
	var seen := unknown_near(Vector2(p.x, p.z), 99, reach * 1.25)
	for q in seen:
		heard[q.id] = true
	game.world.ambience.chime()
	game.world.hud.announce("A wide view", "%d new places marked on your map" % seen.size() if not seen.is_empty() else "The land around is on your map")
	changed.emit()


func to_dict() -> Dictionary:
	return {heard = heard.keys(), viewed = viewed.keys(), pins = pins.duplicate(true), target = target.duplicate(), asked = asked_on}


func from_dict(d: Dictionary) -> void:
	for id: String in d.get("heard", []):
		heard[id] = true
	for id: String in d.get("viewed", []):
		viewed[id] = true
	for p: Dictionary in d.get("pins", []):
		pins.append({x = float(p.x), z = float(p.z)})
	target = d.get("target", {})
	asked_on = int(d.get("asked", -1))
