class_name Townsfolk
extends Node3D
## Everybody on and around the player's land: travellers on the road, customers on their way to the door, people who ask
## for work, and those who work and live here. At the beginning that is hardly anybody.

const ACTIVE := 190.0
const FAR := 165.0                  ## Travellers appear and vanish this far along the road.
const MOST := 7
const TOOLS: Array[String] = ["hammer", "fork", "broom", "knife", "ladle"]
const JOBS: Array[String] = ["farmer", "porter", "idler", "carpenter", "water", "trader", "smith", "farmer", "porter", "idler"]

var world: World
var data: WorldData
var nav := TownNav.new()
var residents: Array[Resident] = []
var travellers: Array[Traveller] = []
var active := false
var danger: Creature

var _tick := 0.0
var _next := 35.0
var _rebake := -1.0
var _baking := false
var _doors: Array[Node3D] = []
var _clock := 0.0


func setup(w: World) -> void:
	world = w
	data = w.data
	w.gameplay.property.changed.connect(func() -> void: _rebake = 1.2)


func _exit_tree() -> void:
	for r in residents:   # Resident and worker know each other; let go so both can be freed.
		r.worker.resident = null
		r.worker = null
	nav.free_map()


func around() -> int:
	return travellers.size() + residents.size()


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
	if _rebake > 0.0:
		_rebake -= delta
		if _rebake <= 0.0 and not _baking:
			_bake()
	_tick -= delta
	if _tick <= 0.0:
		_tick = 0.25
		_watch_for_beasts()
		_road(0.25)
		if nav.baked:
			_people()


func _set_active(on: bool) -> void:
	if on:
		if not world.places.is_settled() or not world.gameplay.property.is_settled():
			return
		active = true
		if not nav.baked and not _baking:
			_bake()
		return
	active = false
	for r in residents:
		if r.body:
			r.body.queue_free()
			r.body = null
	for t in travellers:
		if t.step != Traveller.Step.IN_SHOP and is_instance_valid(t.body):
			t.body.queue_free()
	travellers = travellers.filter(func(t: Traveller) -> bool: return t.step == Traveller.Step.IN_SHOP)


## The walkable ground changes whenever something is built.
func _bake() -> void:
	_baking = true
	nav.bake(data, world.places, [world.gameplay.shop, world.gameplay.property] as Array[Node3D])
	await nav.ready_to_walk
	for i in 3:   # The walk mesh becomes usable after the next physics steps.
		await get_tree().physics_frame
	_baking = false
	_doors.clear()
	for n in get_tree().get_nodes_in_group("doors"):
		if n is Node3D and n.has_method("open_for"):
			_doors.append(n)


func _ground(p: Vector3) -> Vector3:
	return Vector3(p.x, data.height_at(p.x, p.z), p.z)


# ---------------------------------------------------------------- the road

func _road_point(x: float) -> Vector3:
	return _ground(Vector3(x, 0, HomeGenerator.road_z(x, data.world_seed)))


func _road_way(from_x: float, to_x: float) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var n := maxi(ceili(absf(to_x - from_x) / 12.0), 1)
	for i in range(1, n + 1):
		out.append(_road_point(lerpf(from_x, to_x, float(i) / n)))
	return out


## Real seconds between two people who only pass by.
func _pause() -> float:
	var g := world.gameplay
	var t := 170.0 / (1.0 + g.book.rank() * 0.4 + g.property.charm() * 1.2 + (0.5 if g.property.has("guests") else 0.0))
	return t * randf_range(0.6, 1.5) * (1.6 if world.env.state.rain > 0.35 else 1.0)


func _road(dt: float) -> void:
	_next -= dt
	if _next <= 0.0:
		_next = _pause()
		var h := world.env.hour
		if h > 6.5 and h < 20.5 and danger == null and travellers.size() < MOST:
			var roll := randf()
			send("pass" if roll < 0.4 else ("look" if roll < 0.7 else "ask"))
	for t: Traveller in travellers.duplicate():
		_travel(t, dt)


## Puts a new person on the road. CustomerFlow asks for aim "buy".
func send(aim: String, type := "", from := FAR, face := -1) -> Traveller:
	var flow := world.gameplay.shop.customers
	var t := Traveller.new()
	t.aim = aim
	t.type = type if type != "" else CustomerTypes.pick(flow.rng, flow.fame())
	t.side = 1.0 if randf() < 0.5 else -1.0
	t.body = Villager.create(face if face >= 0 else randi(), StringName(CustomerTypes.all()[t.type].role))
	t.body.data = data
	t.body.on_talk = _talk_traveller.bind(t)
	add_child(t.body)
	t.body.place(_road_point(t.side * from), -t.side * PI * 0.5)
	if aim == "ask":
		var wish: Array[StringName] = [&"bread", &"meat_stew", &"candle", &"rope", &"bandage", &"mushroom_soup", &"firewood", &"herbal_tea", &"apple", &"salve"]
		t.item = wish[randi() % wish.size()]
	match aim:
		"pass":
			t.way = _road_way(t.side * from, -t.side * FAR)
		"look", "ask":
			t.way = _road_way(t.side * from, t.side * randf_range(1.0, 7.0))
		"buy":
			t.way = _road_way(t.side * from, 0.4)
			t.way.append_array(_to_door())
	travellers.append(t)
	_walk_on(t)
	return t


## From the road up the path to the point where Customer takes over.
func _to_door() -> Array[Vector3]:
	return [_ground(Vector3(-0.4, 0, 4.0)), _ground(world.gameplay.shop.to_global(Vector3(0.1, 0, 8.2)))]


func _walk_on(t: Traveller) -> bool:
	if t.way.is_empty():
		return false
	t.body.walk_to(t.way.pop_front())
	return true


func _travel(t: Traveller, dt: float) -> void:
	if not is_instance_valid(t.body):
		travellers.erase(t)
		return
	if t.step == Traveller.Step.IN_SHOP or t.body.busy:
		return
	t.body.speed_scale = 2.4 if danger else 1.0
	if t.step == Traveller.Step.LOOK:
		t.wait -= dt
		if danger or t.wait <= 0.0:
			if t.aim != "pass" and danger == null and _tempted(t):
				_send_in(t)
			else:
				_leave(t)
		return
	if t.body.walking or _walk_on(t):
		return
	if t.step == Traveller.Step.AWAY or t.aim == "pass":
		t.body.queue_free()
		travellers.erase(t)
	elif t.aim == "buy":
		_enter(t)
	else:
		t.step = Traveller.Step.LOOK
		t.wait = randf_range(8.0, 16.0) if t.aim == "look" else 45.0
		t.body.face(world.gameplay.shop.global_position)
		t.body.play_gesture(&"think")


func _leave(t: Traveller) -> void:
	t.step = Traveller.Step.AWAY
	t.body.end_gesture()
	var x := t.body.global_position.x
	t.way = []
	if t.body.global_position.z < 3.0:
		t.way = [_ground(Vector3(-0.4, 0, 4.0)), _road_point(0.4)]
		x = 0.4
	t.way.append_array(_road_way(x, -t.side * FAR))
	_walk_on(t)


## Somebody who looks at an open shop with something on its shelves may well come in.
func _tempted(t: Traveller) -> bool:
	var g := world.gameplay
	if not g.shop.customers.has_room():
		return false
	if t.item != &"" and g.shop.stocks(t.item):
		return true
	return g.shop.stock_kinds() > 0 and randf() < 0.15 + 0.35 * g.property.charm() + 0.08 * g.book.rank()


func _send_in(t: Traveller) -> void:
	t.aim = "buy"
	t.step = Traveller.Step.ROAD
	t.body.end_gesture()
	t.way = _road_way(t.body.global_position.x, 0.4)
	t.way.append_array(_to_door())
	_walk_on(t)


func _enter(t: Traveller) -> void:
	var flow := world.gameplay.shop.customers
	if not flow.has_room():
		t.body.play_gesture(&"think")
		_leave(t)
		return
	t.step = Traveller.Step.IN_SHOP
	flow.receive(t.body, t.type, func() -> void: _leave(t))


func _talk_traveller(player: Player, t: Traveller) -> void:
	if t.step in [Traveller.Step.IN_SHOP] or t.body.busy:
		return
	var g := world.gameplay
	var b := t.body
	b.busy = true
	b.stop()
	b.face(player.global_position)
	b.play_gesture("talk")
	var open := g.shop.customers.has_room() and g.shop.stock_kinds() > 0
	var come := false
	var text := TownTalk.traveller(world.env, danger != null)
	if danger == null and not t.spoken:
		if t.item != &"":
			var what := Items.of(t.item).title.to_lower()
			if g.shop.stocks(t.item) and open:
				text = "You have %s? Then I will come in." % what
				come = true
			else:
				text = "Do you sell %s here? No? A pity. I would pay well for it." % what
				g.book.demand[t.item] = minf(g.book.demand.get(t.item, 1.0) + 0.18, 1.6)
				g.ui.notice("People ask for %s" % what, t.item)
		elif open and t.aim != "buy" and t.step != Traveller.Step.AWAY and randf() < 0.55 + 0.1 * g.book.rank():
			text = "A shop, out here? I will have a look."
			come = true
		elif g.chart.asked_on != world.env.day and randf() < 0.4:
			var news := g.chart.rumour(Vector2(data.settlement.x, data.settlement.z), 1 if g.property.has("guests") else 0)
			if news != "":
				g.chart.asked_on = world.env.day
				text = news
	t.spoken = true
	world.hud.toast("%s: %s" % [b.person_name, text])
	await get_tree().create_timer(2.8, false).timeout
	if not is_instance_valid(b):
		return
	b.busy = false
	b.end_gesture()
	if come:
		_send_in(t)
	elif t.step == Traveller.Step.LOOK:
		_leave(t)
	else:
		t.way.push_front(_ground(b.global_position + Vector3(0.1, 0, 0)))


# ---------------------------------------------------------------- people of the property

## Matches the bodies with the people Production knows: hired ones and today's applicants.
func _people() -> void:
	var prod := world.gameplay.production
	for w: Worker in prod.people.values():
		if w.resident == null and (w.hired() or (world.env.hour > 7.5 and world.env.hour < 16.5)):
			var r := Resident.new()
			r.id = w.id
			r.job = w.job
			r.role = role_of(w.job)
			r.worker = w
			w.resident = r
			residents.append(r)
	_homes()
	for r: Resident in residents.duplicate():
		if r.body == null:
			_embody(r)
			return   # One new person at a time keeps the frame time even.
	for r: Resident in residents.duplicate():
		_live(r)


## Beds are given out in the order people were hired.
func _homes() -> void:
	var beds: Array[Dictionary] = []
	for s in world.gameplay.property.all:
		if s.is_finished() and s.def.has("beds"):
			var e: Array = SettlementBuilder.ENTRANCES[s.def.model]
			for i in int(s.def.beds):
				var a := i * 2.4
				beds.append({inside = s.global_transform * Vector3(e[2] + cos(a) * 0.8, 0.3, e[3] + sin(a) * 0.6), yaw = a})
	if world.gameplay.book.tier == 2:
		for i in 2:
			beds.append({inside = world.gameplay.shop.to_global(Vector3(-1.0 + i * 2.0, Shop.UPPER, -2.2)), yaw = i * 2.0})
	var n := 0
	for r in residents:
		if r.worker.hired():
			r.home = beds[n % beds.size()] if not beds.is_empty() else {}
			n += 1


static func role_of(job: String) -> StringName:
	return {smith = &"worker", farmer = &"villager", porter = &"worker", trader = &"merchant", carpenter = &"worker"}.get(job, &"villager")


func _embody(r: Resident) -> void:
	r.body = Villager.create(hash([data.world_seed, r.id, "person"]), r.role, TOOLS.duplicate())
	r.body.data = data
	r.body.nav_map = nav.map
	r.body.on_talk = _talk.bind(r)
	r.body.on_deal = func(_p: Player) -> void: world.gameplay.ui.open_hire(r.worker)
	r.body.deal_text = func() -> String: return "Talk about the work" if r.worker.hired() else "Offer work"
	add_child(r.body)
	var plan := r.wanted_plan(world.env.hour)
	if r.worker.hired() or world.env.hour > 9.0:
		_choose(r, plan, true)
	else:
		r.body.place(_road_point(70.0 if r.id % 2 == 0 else -70.0), 0.0)
		_choose(r, plan)


func _choose(r: Resident, plan: String, at_once := false) -> void:
	r.plan = plan
	r.arrived = false
	r.spot = _spot(r, plan)
	r.body.carry(r.spot.get("carry", ""))
	r.body.visible = true
	r.body.pose = "idle"
	r.body.hold("")
	if at_once:
		r.body.place(r.spot.pos, r.spot.yaw)
		_settle_down(r)
	else:
		r.body.walk_to(r.spot.pos)


func _yard(x: float, z: float) -> Vector3:
	return nav.snap(HomeYard.to_world(data, Vector2(x, z)))


func _spot(r: Resident, plan: String) -> Dictionary:
	var prop := world.gameplay.property
	var a := r.id * 2.4
	match plan:
		"work":
			var s := world.gameplay.production.post_of(r.worker)
			s.pos = nav.snap(s.pos)
			return s
		"sleep":
			if not r.home.is_empty():
				return {pos = nav.snap(r.home.inside), yaw = r.home.yaw, pose = "idle", hidden = false}
		"seek":
			return {pos = _yard(HomeYard.BOARD.x + 1.0 + (r.id % 3) * 1.1, HomeYard.BOARD.y - 1.8), yaw = PI + 0.3, pose = "idle", hidden = false}
		"leave":
			return {pos = nav.snap(_road_point(76.0 if r.id % 2 == 0 else -76.0)), yaw = 0.0, pose = "idle", hidden = true}
		"meal":
			var inn := prop.find("tavern")
			if inn:
				return {pos = nav.snap(inn.global_transform * Vector3(0.2 + cos(a) * 1.6, 0.4, 3.0 + sin(a) * 1.2)), yaw = a + PI, pose = "idle", hidden = false}
	# Evenings and meals: around a fire if there is one, otherwise by the well.
	var c := HomeYard.to_world(data, HomeYard.WELL)
	var pit := prop.find("campfire")
	if pit:
		c = pit.global_position
	elif world.gameplay.shop.kitchen.stage == "camp":
		c = world.gameplay.shop.kitchen.stations.fire.global_position
	return {pos = nav.snap(_ground(c + Vector3(cos(a), 0, sin(a)) * 2.1)), yaw = atan2(-cos(a), -sin(a)), pose = "idle", hidden = false}


func _settle_down(r: Resident) -> void:
	r.arrived = true
	r.body.face_yaw(r.spot.yaw)
	r.body.pose = r.spot.pose
	r.body.visible = not r.spot.hidden
	r.body.hold(r.spot.get("tool", ""))


func _live(r: Resident) -> void:
	if r.body.busy:
		return
	if danger:
		if r.plan != "hide":
			_choose(r, "sleep")
			r.plan = "hide"
			r.body.speed_scale = 2.6
		elif not r.arrived and not r.body.walking:
			r.body.speed_scale = 1.0
			_settle_down(r)
			r.body.pose = "cower"
		_open_doors(r.body)
		return
	r.body.speed_scale = 1.0
	var plan := r.wanted_plan(world.env.hour)
	if plan != r.plan:
		_choose(r, plan)
	if r.plan == "work":
		_follow_orders(r)
	if r.arrived:
		if r.plan == "leave":
			_farewell(r)
		elif r.plan in ["social", "meal"]:   # Whoever sits together takes turns talking.
			r.body.pose = "talk" if residents.size() > 1 and (r.id + int(_clock / 7.0 + r.id * 0.5)) % 2 == 0 else "idle"
		return
	if r.body.walking:
		_open_doors(r.body)
	elif r.body.global_position.distance_to(r.spot.pos) < 3.2:
		_settle_down(r)
	else:
		r.body.walk_to(r.spot.pos)


func _farewell(r: Resident) -> void:
	r.body.queue_free()
	r.worker.resident = null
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


func _open_doors(v: Villager) -> void:
	for d in _doors:
		if is_instance_valid(d) and d.global_position.distance_squared_to(v.global_position) < 4.0:
			d.call("open_for", v)


func _watch_for_beasts() -> void:
	danger = null
	for c in world.creatures.creatures:
		if is_instance_valid(c) and not c.dead and c.def.damage > 0.0 and c.def.radius > 0.25 and Vector2(c.global_position.x - data.settlement.x, c.global_position.z - data.settlement.z).length() < 48.0:
			danger = c
			return


func _talk(player: Player, r: Resident) -> void:
	var b := r.body
	b.face(player.global_position)
	if b.walking:
		b.stop()
		r.arrived = false
	b.play_gesture("talk")
	b.busy = true
	world.hud.toast("%s: %s" % [b.person_name, "I heard there is work here. I can start today." if not r.worker.hired() else TownTalk.line_for(r, world.env, danger != null)])
	await get_tree().create_timer(3.2, false).timeout
	if is_instance_valid(b):
		b.busy = false
		b.end_gesture()
		if r.arrived:
			b.face_yaw(r.spot.yaw)
