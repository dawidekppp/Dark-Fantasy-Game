class_name Outposts
extends Node3D
## Hamlets and merchant camps with people in them. One of them trades; the others work, talk and sit by the fire.

const RANGE := 170.0
## Local x, z, yaw, pose, by day. The first is the trader. A pair of points means walking between them.
const SPOTS := {
	hamlet = [[1.2, 8.6, 0.3, "idle"], [-10.0, 7.6, 0.2, "sweep"], [8.0, 9.6, -0.2, "reach"], [1.7, -4.0, 2.9, "idle", 12.0, 4.0]],
	merchant_camp = [[5.0, 3.0, -2.3, "idle"], [0.2, 2.0, PI, "sit"], [-4.6, 1.8, 1.2, "idle", 2.6, 8.4]],
}
const NIGHT_SPOTS := {hamlet = [], merchant_camp = [[1.5, 1.5, -2.4, "idle"], [0.2, 2.0, PI, "sit"], [-2.0, -1.4, 1.0, "guard"]]}

var game: Gameplay
var all: Dictionary[String, Outpost] = {}
var _people: Dictionary[String, Array] = {}    ## id -> Villager
var _timer := 0.0
var _told: Dictionary[String, int] = {}


func setup(g: Gameplay) -> void:
	game = g
	for p in g.world.data.pois:
		if Outpost.KINDS.has(p.type):
			all[p.id] = Outpost.new(p)
			all[p.id].restock(1, g.rng)


func _process(delta: float) -> void:
	_timer -= delta
	if game == null or _timer > 0.0 or not game.world.ready_to_play:
		return
	_timer = 1.0
	var f := game.world.player.global_position
	for id in all:
		var p := all[id].place
		var away := Vector2(p.x - f.x, p.z - f.z).length()
		if away < RANGE and not _people.has(id) and game.world.places.is_settled():
			_arrive(id)
		elif away > RANGE + 40.0 and _people.has(id):
			for v: Villager in _people[id]:
				v.queue_free()
			_people.erase(id)
		elif _people.has(id):
			_routine(id)


func is_night() -> bool:
	return game.world.env.hour < 6.0 or game.world.env.hour > 21.0


func _at(o: Outpost, x: float, z: float) -> Vector3:
	var v := Vector2(x, z).rotated(-o.place.rot)
	return Vector3(o.place.x + v.x, game.world.data.height_at(o.place.x + v.x, o.place.z + v.y), o.place.z + v.y)


func _arrive(id: String) -> void:
	var o := all[id]
	o.restock(game.world.env.day, game.rng)
	var list: Array[Villager] = []
	for i: int in o.def().people:
		var role := &"merchant" if i == 0 else (&"villager" if o.place.type == "hamlet" else &"traveller")
		var v := Villager.create(hash([game.world.data.world_seed, id, i]), role, ["broom"] as Array[String])
		v.data = game.world.data
		v.on_talk = _talk.bind(id, i)
		if i == 0:
			v.on_deal = func(_p: Player) -> void: game.ui.open_trade(o, v)
			v.deal_text = func() -> String: return "Trade"
		add_child(v)
		v.arrived.connect(func() -> void: v.set_meta("rest", randf_range(6.0, 16.0)))
		list.append(v)
	_people[id] = list
	_routine(id, true)


func _routine(id: String, at_once := false) -> void:
	var o := all[id]
	var spots: Array = NIGHT_SPOTS[o.place.type] if is_night() else SPOTS[o.place.type]
	for i in _people[id].size():
		var v: Villager = _people[id][i]
		var there := i < spots.size()
		v.visible = there
		v.collision_layer = Villager.LAYER if there else 0
		if not there or v.busy:
			continue
		var s: Array = spots[i]
		var changed: bool = not v.has_meta("night") or v.get_meta("night") != is_night()
		if at_once or changed:
			v.set_meta("night", is_night())
			v.place(_at(o, s[0], s[1]) + Vector3(0, 0.05, 0), o.place.rot + s[2])
			v.pose = s[3]
			v.hold("broom" if s[3] == "sweep" else "")
			v.set_meta("rest", randf_range(4.0, 12.0))
			v.set_meta("away", false)
		elif s.size() > 4 and not v.walking:
			var rest: float = v.get_meta("rest", 5.0) - 1.0
			v.set_meta("rest", rest)
			if rest <= 0.0:
				var out: bool = not v.get_meta("away", false)
				v.set_meta("away", out)
				v.carry("basket" if out else "")
				v.walk_to(_at(o, s[4], s[5]) if out else _at(o, s[0], s[1]))


## Everybody has something to say, and once a day somebody knows of a place.
func _talk(player: Player, id: String, i: int) -> void:
	var v: Villager = _people[id][i]
	var o := all[id]
	v.face(player.global_position)
	v.play_gesture("talk")
	v.busy = true
	var text := ""
	if _told.get(id, -1) != game.world.env.day:
		text = game.chart.rumour(Vector2(o.place.x, o.place.z), 1 if i == 0 else 0)
		if text != "":
			_told[id] = game.world.env.day
	if text == "":
		var lines: Array = Outpost.FOLK[o.place.type]
		var n: int = v.get_meta("line", i) + 1
		v.set_meta("line", n)
		text = lines[n % lines.size()]
	game.world.hud.toast("%s: %s" % [v.person_name, text])
	await get_tree().create_timer(3.5, false).timeout
	if is_instance_valid(v):
		v.busy = false
		v.end_gesture()


## Goods the player has with them at this trader: pack, cart, and a boat at the jetty.
func sources(near: Vector3) -> Array[Inventory]:
	var out: Array[Inventory] = [game.pack]
	if game.cart and game.cart.global_position.distance_to(near) < 60.0:
		out.append(game.cart.cargo)
	out.append_array(game.boats.near(near, 140.0))
	return out


func morning(today: int) -> void:
	for o in all.values():
		if not _people.has(o.id):
			o.restock(today, game.rng)


func to_dict() -> Dictionary:
	var d := {told = _told.duplicate(), at = {}}
	for id in all:
		d.at[id] = all[id].to_dict()
	return d


func from_dict(d: Dictionary) -> void:
	for id: String in d.get("at", {}):
		if all.has(id):
			all[id].from_dict(d.at[id])
	for id: String in d.get("told", {}):
		_told[id] = int(d.told[id])
