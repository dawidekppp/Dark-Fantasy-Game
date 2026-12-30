class_name Townsfolk
extends Node3D
## The people of Hollowmere: who lives where, what they do through the day, visitors on the road, and what
## happens when a beast walks in. Everything follows from the world seed and the clock, so nothing needs saving.

const JOBS := ["smith", "farmer", "porter", "trader", "innkeeper", "carpenter", "water", "idler", "farmer", "porter", "trader", "idler", "carpenter", "farmer", "water", "idler"]
const JOB_PLACE := {smith = "smithy", farmer = "farm", porter = "warehouse", trader = "market", innkeeper = "tavern", carpenter = "workshop", guard = "gate", water = "well"}
const JOB_POSE := {smith = "hammer", farmer = "fork", trader = "idle", innkeeper = "sweep", carpenter = "hammer", guard = "guard", water = "idle", porter = "idle", idler = "idle"}
const JOB_PROP := {smith = "hammer", farmer = "fork", innkeeper = "broom", carpenter = "hammer", guard = "spear"}
const TOOLS: Array[String] = ["hammer", "fork", "broom", "knife", "ladle"]   ## Everybody but the guards can be hired, so everybody can hold these.
const ACTIVE := 190.0
const MAX_VISITORS := 3

var world: World
var data: WorldData
var nav := TownNav.new()
var residents: Array[Resident] = []
var places: Array[Dictionary] = []
var active := false
var danger: Creature

var _root: Node3D
var _building := false
var _queue: Array[Resident] = []
var _tick := 0.0
var _next_visitor := 40.0
var _visitor_id := 1000
var _doors: Array[Node3D] = []
var _clock := 0.0


func setup(w: World) -> void:
	world = w
	data = w.data


func _process(delta: float) -> void:
	if world == null or not world.ready_to_play:
		return
	_clock += delta
	var p := world.player.global_position
	var near := Vector2(p.x - data.settlement.x, p.z - data.settlement.z).length() < ACTIVE + (25.0 if active else 0.0)
	if near != active:
		_set_active(near)
	if not active:
		return
	if not _queue.is_empty():   # One new person per frame keeps the frame time even.
		_embody(_queue.pop_front())
	_tick -= delta
	if _tick <= 0.0:
		_tick = 0.25
		_update(0.25)


# ---------------------------------------------------------------- coming and going

func _set_active(on: bool) -> void:
	if on:
		_root = _find_root()
		if _root == null or _building or not world.places.is_settled():
			return
		active = true
		if not nav.map.is_valid():
			_building = true
			_find_places()
			nav.bake(data, _root, [world.gameplay.shop, world.gameplay.projects] as Array[Node3D])
			await nav.ready_to_walk
			for i in 3:   # The walk mesh becomes usable after the next physics steps.
				await get_tree().physics_frame
			_building = false
			_settle()
		_doors.clear()
		for n in get_tree().get_nodes_in_group("interactable"):
			if n is Node3D and n.has_method("open_for") and _root.is_ancestor_of(n):
				_doors.append(n)
		_queue = residents.filter(func(r: Resident) -> bool: return r.body == null)
	else:
		active = false
		_queue.clear()
		for r in residents:
			if r.body:
				r.body.queue_free()
				r.body = null
		residents = residents.filter(func(r: Resident) -> bool: return r.job != "visitor")


func _exit_tree() -> void:
	for r in residents:   # Resident and worker know each other; let go so both can be freed.
		if r.worker:
			r.worker.resident = null
			r.worker = null
	nav.free_map()


func _find_root() -> Node3D:
	for poi in data.pois:
		if poi.type == "settlement" and world.places._live.has(poi.id):
			return world.places._live[poi.id]
	return null


## Uses the settlement's own list of places when it offers one, otherwise the simple first layout.
func _find_places() -> void:
	var builder: GDScript = load("res://src/world/settlement_builder.gd")
	for m in builder.get_script_method_list():
		if m.name == "places":
			places.assign(builder.call("places", data))
	if places.is_empty():
		for l: Array in [["house", 19, -8], ["house", 20, 9], ["house", 5, 21], ["house", -13, 18], ["house", -22, 1], ["well", 0, 0], ["shop", 0, -19], ["market", 9.5, -13.5], ["tavern", -13, -13]]:
			var v := Vector2(l[1], l[2]).rotated(-data.settlement_rot)
			var yaw := data.settlement_rot + (0.0 if l[0] == "shop" else atan2(-l[1], -l[2]))
			var pos := _ground(Vector3(data.settlement.x + v.x, 0, data.settlement.z + v.y))
			var out := Vector3(sin(yaw), 0, cos(yaw)) * (4.6 if l[0] in ["house", "shop"] else 1.8)
			places.append({id = "%s%d" % [l[0], places.size()], kind = l[0], name = String(l[0]).capitalize(), pos = pos, door = _ground(pos + out), yaw = yaw})


func _of_kind(kind: String) -> Array[Dictionary]:
	return places.filter(func(p: Dictionary) -> bool: return p.kind == kind)


## Gives every resident a home and a job. Runs once.
func _settle() -> void:
	var homes := _of_kind("house")
	if homes.is_empty():
		homes = places
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([data.world_seed, "town"])
	var gates := maxi(_of_kind("gate").size(), 1)
	var jobs: Array = JOBS.duplicate()
	for i in clampi(gates * 2, 2, 6):
		jobs.append("guard")
	for i in jobs.size():
		var r := Resident.new()
		r.worker = world.gameplay.production.people.get(i)
		if r.worker:
			r.worker.resident = r
		r.id = i
		r.job = jobs[i]
		r.role = role_of(r.job)
		r.home = homes[i % homes.size()]
		var fitting := _of_kind(JOB_PLACE.get(r.job, "well"))
		if r.job == "carpenter":
			var shops := fitting.filter(func(p: Dictionary) -> bool: return String(p.id).begins_with("workshop"))
			fitting = shops if not shops.is_empty() else fitting
		if fitting.is_empty():
			fitting = _of_kind("market") + _of_kind("well")
		r.work = fitting[(i / 2 if r.job == "guard" else i) % fitting.size()] if not fitting.is_empty() else r.home
		r.shift = rng.randf_range(-0.45, 0.45)
		r.errand = rng.randf_range(20.0, 90.0)
		residents.append(r)


static func role_of(job: String) -> StringName:
	return {smith = &"worker", farmer = &"villager", porter = &"worker", trader = &"merchant", carpenter = &"worker", guard = &"guard"}.get(job, &"villager")


func _hired(r: Resident) -> bool:
	return r.worker != null and r.worker.hired()


## Creates the body and puts it straight where the hour says the person should be.
func _embody(r: Resident) -> void:
	if r.body or not active:
		return
	var props: Array[String] = []
	if JOB_PROP.has(r.job):
		props.append(JOB_PROP[r.job])
	if r.job == "guard":
		props.append("sword")
	elif r.job != "visitor":
		props = TOOLS.duplicate()
	r.body = Villager.create(hash([data.world_seed, r.id, "person"]), r.role, props)
	r.body.data = data
	r.body.nav_map = nav.map
	r.body.on_talk = _talk.bind(r)
	if r.worker:
		r.body.on_deal = func(_p: Player) -> void: world.gameplay.ui.open_hire(r.worker)
		r.body.deal_text = func() -> String: return "Talk about the work" if r.worker.hired() else "Offer work"
	add_child(r.body)
	if r.job == "visitor":
		r.body.place(_road_end(r.id), 0.0)
		_choose(r, "visit")
		return
	_choose(r, r.wanted_plan(world.env.hour, _wet()), true)


# ---------------------------------------------------------------- routine

func _wet() -> bool:
	return world.env.state.rain > 0.35


func _ground(p: Vector3) -> Vector3:
	return Vector3(p.x, data.height_at(p.x, p.z), p.z)


func _front(place: Dictionary, distance := 1.6, side := 0.0) -> Vector3:
	var f := Vector3(sin(place.yaw), 0, cos(place.yaw))
	var base: Vector3 = place.get("door", place.pos)
	return nav.snap(_ground(base + f * distance + f.cross(Vector3.UP) * side))


func _choose(r: Resident, plan: String, at_once := false) -> void:
	r.plan = plan
	r.arrived = false
	r.carrying_back = false
	r.spot = _spot(r, plan)
	r.body.carry(r.spot.get("carry", ""))
	r.body.visible = true
	r.body.pose = "idle"
	r.body.hold("spear" if r.job == "guard" else "")
	if at_once:
		r.body.place(r.spot.pos, r.spot.yaw)
		_settle_down(r)
	else:
		r.body.walk_to(r.spot.pos)


## Where someone stands for a plan. Slots around shared places depend on the id, so people do not overlap.
func _spot(r: Resident, plan: String) -> Dictionary:
	var side := float(r.id % 5) - 2.0
	if plan == "work" and _hired(r):
		var s := world.gameplay.production.post_of(r.worker)
		s.pos = nav.snap(s.pos)
		return s
	match plan:
		"sleep":
			if r.home.has("inside"):
				var a := r.id * 2.4
				return {pos = nav.snap(r.home.inside + Vector3(cos(a), 0, sin(a)) * 0.9), yaw = a, pose = "idle", hidden = false}
			return {pos = _front(r.home, 0.3), yaw = r.home.yaw + PI, pose = "idle", hidden = true}
		"work":
			var pose: String = JOB_POSE.get(r.job, "idle")
			if r.job == "guard":
				return {pos = _front(r.work, 0.8, 2.6 if r.id % 4 < 2 else -2.6), yaw = r.work.yaw, pose = pose, hidden = false}
			if r.job == "farmer":
				return {pos = _front(r.work, 4.0 + r.id % 3, side * 1.8), yaw = r.id * 1.9, pose = pose, hidden = false}
			if r.job in ["innkeeper", "smith", "carpenter"] and r.work.has("inside"):
				return {pos = nav.snap(r.work.inside + Vector3(cos(r.work.yaw), 0, -sin(r.work.yaw)) * 0.8 * (r.id % 2)), yaw = r.work.yaw + (0.0 if r.job == "innkeeper" else PI), pose = pose, hidden = false}
			return {pos = _front(r.work, 1.5, side * 0.9), yaw = r.work.yaw + PI * (1.0 if pose == "hammer" else 0.0), pose = pose, hidden = false}
		"meal", "shelter":
			var inns := _of_kind("tavern")
			var inn: Dictionary = inns[0] if not inns.is_empty() else r.home
			if inn.has("inside"):
				var a := r.id * 2.4
				return {pos = nav.snap(inn.inside + Vector3(cos(a), 0, sin(a)) * (1.2 + 0.35 * (r.id % 4))), yaw = a + PI, pose = "talk" if r.id % 3 == 0 else "idle", hidden = false}
			if plan == "shelter":
				return _spot(r, "sleep")
			return {pos = _front(inn, 1.2 + (r.id % 2), side * 1.1), yaw = inn.yaw + PI, pose = "idle", hidden = false}
		"visit":
			var stops := _of_kind("market") + _of_kind("tavern") + _of_kind("shop") + _of_kind("well")
			var s: Dictionary = stops[(r.id + r.line) % stops.size()]
			return {pos = _front(s, 2.2, side * 0.8), yaw = s.yaw + PI, pose = "idle", hidden = false}
		"leave":
			return {pos = _road_end(r.id), yaw = 0.0, pose = "idle", hidden = true}
	# Social: pairs meet around the well and the market and face each other.
	var pair := r.id / 2
	var spots := _of_kind("well") + _of_kind("market")
	var c: Dictionary = spots[pair % spots.size()] if not spots.is_empty() else r.home
	var ang := pair * 1.7 + data.settlement_rot
	var mid: Vector3 = c.pos + Vector3(cos(ang), 0, sin(ang)) * (4.2 + pair % 3)
	var face := ang + (PI if r.id % 2 == 0 else 0.0)
	var pos := mid - Vector3(sin(face), 0, cos(face)) * 0.62
	return {pos = nav.snap(_ground(pos)), yaw = face, pose = "talk" if r.id % 2 == int(_clock / 9.0) % 2 else "idle", hidden = false}


func _road_end(n: int) -> Vector3:
	var gates := _of_kind("gate")
	if not gates.is_empty():
		return _front(gates[n % gates.size()], 22.0)
	var a := data.settlement_rot + (PI * 0.5 if n % 2 == 0 else -PI * 0.5)
	return nav.snap(_ground(data.settlement + Vector3(sin(a), 0, cos(a)) * 52.0))


func _settle_down(r: Resident) -> void:
	r.arrived = true
	r.body.face_yaw(r.spot.yaw)
	r.body.pose = r.spot.pose
	r.body.visible = not r.spot.hidden
	if r.plan == "work" and _hired(r):
		r.body.hold(r.spot.tool)
	elif r.plan == "work" and JOB_PROP.has(r.job):
		r.body.hold(JOB_PROP[r.job])


func _update(dt: float) -> void:
	_watch_for_beasts()
	_visitors(dt)
	var wet := _wet()
	var gone: Array[Resident] = []
	for r in residents:
		if r.body == null or r.body.busy:
			continue
		if r.foe or (danger and r.job != "guard"):
			_face_danger(r, dt)
			continue
		if r.job == "visitor":
			r.leaves_at -= dt
		var plan := r.wanted_plan(world.env.hour, wet)
		if plan != r.plan:
			_choose(r, plan)
		if r.plan == "work" and _hired(r):
			_follow_orders(r)
		if not r.arrived:
			if not r.body.walking:
				if r.plan == "leave":
					gone.append(r)
				elif r.body.global_position.distance_to(r.spot.pos) < 3.2:
					_settle_down(r)
				else:
					r.body.walk_to(r.spot.pos)
			else:
				_open_doors(r.body)
			continue
		if r.plan in ["social", "meal"] and r.spot.pose != "hammer":   # Conversation partners take turns.
			r.body.pose = "talk" if (r.id + int(_clock / 7.0 + r.id * 0.5)) % 2 == 0 else "idle"
		_errands(r, dt)
	for r in gone:
		r.body.queue_free()
		residents.erase(r)


## Hired people go where their work is now and show what they are doing.
func _follow_orders(r: Resident) -> void:
	var s := world.gameplay.production.post_of(r.worker)
	if s.key != r.spot.get("key", ""):
		s.pos = nav.snap(s.pos)
		r.spot = s
		r.arrived = false
		r.body.visible = true
		r.body.pose = "idle"
		r.body.hold("")
		r.body.carry(s.carry)
		r.body.walk_to(s.pos)
	elif r.arrived and (s.pose != r.spot.pose or s.tool != r.spot.tool):
		r.spot.pose = s.pose
		r.spot.tool = s.tool
		r.body.pose = s.pose
		r.body.hold(s.tool)


## Short trips away from the workplace: porters and water carriers haul, others stretch their legs.
func _errands(r: Resident, dt: float) -> void:
	if (r.plan != "work" and r.plan != "visit") or (r.plan == "work" and _hired(r)):
		return
	r.errand -= dt
	if r.errand > 0.0 or r.job == "guard":
		return
	var hauls := r.job in ["porter", "water", "farmer", "trader"]
	r.errand = randf_range(10.0, 25.0) if hauls else randf_range(50.0, 120.0)
	r.arrived = false
	r.body.pose = "idle"
	if r.job == "visitor":
		r.line += 1
		r.spot = _spot(r, "visit")
	elif r.carrying_back or not hauls:
		r.carrying_back = false
		r.body.carrying = ""
		r.spot = _spot(r, "work")
	else:
		var goals := _of_kind("market") + _of_kind("tavern") + _of_kind("warehouse") + _of_kind("workshop")
		goals = goals.filter(func(p: Dictionary) -> bool: return p.id != r.work.id)
		if goals.is_empty():
			return
		r.carrying_back = true
		r.body.hold("")
		r.body.carrying = "sack" if r.job in ["porter", "farmer"] else "basket"
		var g: Dictionary = goals[randi() % goals.size()]
		r.spot = {pos = _front(g, 1.8, randf_range(-1.5, 1.5)), yaw = g.yaw + PI, pose = "idle", hidden = false}
	r.body.walk_to(r.spot.pos)


func _open_doors(v: Villager) -> void:
	for d in _doors:
		if is_instance_valid(d) and d.global_position.distance_squared_to(v.global_position) < 4.0:
			d.call("open_for", v)


func _visitors(dt: float) -> void:
	_next_visitor -= dt
	if _next_visitor > 0.0 or world.env.hour < 8.0 or world.env.hour > 17.0 or danger or _of_kind("market").is_empty():
		return
	_next_visitor = randf_range(45.0, 110.0)
	if residents.filter(func(r: Resident) -> bool: return r.job == "visitor").size() >= MAX_VISITORS + (3 if world.gameplay.projects.has("guests") else 0):
		return
	var r := Resident.new()
	_visitor_id += 1
	r.id = _visitor_id + world.env.day * 100
	r.job = "visitor"
	r.role = [&"traveller", &"merchant", &"traveller", &"villager", &"noble"][randi() % 5]
	r.home = places[0]
	r.work = places[0]
	r.leaves_at = randf_range(120.0, 260.0)
	r.errand = randf_range(20.0, 50.0)
	residents.append(r)
	_queue.append(r)


# ---------------------------------------------------------------- danger

func _watch_for_beasts() -> void:
	danger = null
	for c in world.creatures.creatures:
		if is_instance_valid(c) and not c.dead and c.def.damage > 0.0 and c.def.radius > 0.25 and Vector2(c.global_position.x - data.settlement.x, c.global_position.z - data.settlement.z).length() < 72.0:
			danger = c
			break
	for r in residents:
		if r.job == "guard" and r.body and r.foe == null and danger and r.plan == "work":
			r.foe = danger
			r.body.hold("sword")


## Guards run at the beast, everybody else runs home.
func _face_danger(r: Resident, dt: float) -> void:
	if r.job != "guard":
		if r.plan != "hide":
			_choose(r, "sleep")
			r.plan = "hide"
			r.body.speed_scale = 2.8
		elif not r.arrived and not r.body.walking:
			r.body.speed_scale = 1.0
			_settle_down(r)
			r.body.pose = "cower"
		_open_doors(r.body)
		return
	if r.foe == null or not is_instance_valid(r.foe) or r.foe.dead or danger == null:
		r.foe = null
		r.body.speed_scale = 1.0
		r.plan = ""
		return
	r.strike -= dt
	var gap := r.body.global_position.distance_to(r.foe.global_position) - r.foe.radius()
	r.body.speed_scale = 3.0
	if gap > 1.7:
		r.body.walk_to(r.foe.global_position)
	else:
		r.body.stop()
		r.body.face(r.foe.global_position)
		if r.strike <= 0.0:
			r.strike = 1.5
			r.body.play_gesture("attack1" if randf() < 0.5 else "attack2")
			r.foe.take_hit(14.0, r.body)


func _talk(player: Player, r: Resident) -> void:
	r.body.face(player.global_position)
	if r.body.walking:
		r.body.stop()
		r.arrived = false
	r.body.play_gesture("talk")
	r.greeted = _clock
	r.body.busy = true
	var chart := world.gameplay.chart
	if danger == null and chart.asked_on != world.env.day and (r.job in ["visitor", "guard", "innkeeper"] or r.line > 1):   # Word of a place, once a day.
		var news := chart.rumour(Vector2(data.settlement.x, data.settlement.z), 1 if world.gameplay.projects.has("guests") and r.job == "visitor" else 0)
		if news != "":
			chart.asked_on = world.env.day
			world.hud.toast("%s: %s" % [r.body.person_name, news])
			_end_talk(r)
			return
	world.hud.toast("%s: %s" % [r.body.person_name, TownTalk.line_for(r, world.env, danger != null)])
	_end_talk(r)


func _end_talk(r: Resident) -> void:
	await get_tree().create_timer(3.5, false).timeout
	if r.body:
		r.body.busy = false
		r.body.end_gesture()
		if r.arrived:
			r.body.face_yaw(r.spot.yaw)
