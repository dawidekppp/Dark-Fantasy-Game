class_name Customer
extends Node3D
## One visit: walk in, look at shelves, judge the goods, queue, pay, leave. The body only walks and gestures.

enum State { COMING, BROWSING, LOOKING, QUEUE, LEAVING, GONE }

var flow: CustomerFlow
var type := "villager"
var temper := "plain"             ## Personality, see CustomerTypes.tempers().
var guest := {}                    ## Set when this is somebody who was here before.
var title := ""
var purse := 50
var patience := 30.0
var state := State.COMING
var basket: Array[ItemStack] = []
var bill := 0
var mood := 0.55
var waited := 0.0
var place := -1                    ## Position in the queue.
var body: Villager
var _after := Callable()
var remarks := PackedStringArray()

var _path: Array[Vector3] = []
var _plan: Array[Array] = []       ## [fixture, slot]
var _timer := 0.0
var _standing := false
var _stuck := 0.0
var _last := Vector3.ZERO
var _say := Label3D.new()
var _say_time := 0.0
var _parcel: Node3D


func setup(f: CustomerFlow, kind: String, rng: RandomNumberGenerator, who: Villager, after: Callable) -> void:
	flow = f
	type = kind
	var t: Dictionary = CustomerTypes.all()[kind]
	temper = CustomerTypes.pick_temper(rng)
	for g in f.shop.game.book.guests:
		if int(g.seed) == who.look_seed:
			guest = g
			temper = g.temper
			who.person_name = g.name
			mood += 0.08
	var range_ := CustomerTypes.purse_of(kind, temper)
	purse = roundi(rng.randf_range(range_.x, range_.y) * (1.2 if not guest.is_empty() else 1.0))
	patience = t.patience * float(CustomerTypes.temper(temper).patience) * (1.25 if f.shop.game.book.has(&"fittings") else 1.0)
	body = who
	title = who.person_name
	_after = after
	body.ground = f.ground_height
	body.nav_map = RID()
	body.busy = true
	body.speed_scale = 1.0
	body.arrived.connect(_next_point)
	_say.font = UiKit.body_font()
	_say.font_size = 44
	_say.pixel_size = 0.0028
	_say.outline_size = 12
	_say.outline_modulate = Color(0, 0, 0, 0.8)
	_say.modulate = UiKit.BONE
	_say.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_say.no_depth_test = true
	_say.position.y = 2.02
	_say.visibility_range_end = 11.0
	body.add_child(_say)
	_go([Vector3(0, 0, 6.2)] as Array[Vector3], ShopLayout.DOOR + Vector3(0, 0, -1.0))


## The visit is over. The person goes on living as a traveller, or is gone when nobody is near.
func let_go(alive: bool) -> void:
	if is_instance_valid(body):
		body.arrived.disconnect(_next_point)
		body.busy = false
		body.ground = Callable()
		_say.queue_free()
		if alive:
			_after.call()
		else:
			body.queue_free()
	queue_free()


func at() -> Vector3:
	return flow.shop.to_local(body.global_position)


func say(text: String) -> void:
	_say.text = text
	_say_time = 3.2
	_say.modulate.a = 1.0


func _go(first: Array[Vector3], to: Vector3) -> void:
	_standing = false
	_path = first
	var from := first[-1] if not first.is_empty() else at()
	_path.append_array(flow.shop.layout.path(from, to))
	_next_point()


func _next_point() -> void:
	if state == State.GONE:
		return
	if _path.is_empty():
		_arrived()
		return
	var p := flow.shop.to_global(_path.pop_front())
	p.y = flow.ground_height(p)
	body.walk_to(p)


func _arrived() -> void:
	_standing = true
	match state:
		State.COMING:
			state = State.BROWSING
			_plan = flow.plan_for(type, purse, temper)
			if _plan.is_empty():
				# Look around at one shelf before giving up.
				var f: ShelfFixture = flow.shop.fixtures.pick_random()
				_plan = [[f, 4]]
				var miss := flow.missed(type, temper)
				var book := flow.shop.game.book
				book.asked[miss] = book.asked.get(miss, 0) + 1
				remarks.append("No %s here." % CustomerFlow.word_for(miss))
			elif not guest.is_empty():
				say("Good to be back.")
			elif CustomerTypes.temper(temper).has("say") and flow.rng.randf() < 0.6:
				say(CustomerTypes.temper(temper).say)
			_look_next()
		State.BROWSING:
			state = State.LOOKING
			_timer = flow.rng.randf_range(1.4, 2.6)
			body.face(_plan[0][0].spot(_plan[0][1]))
			body.play_gesture(&"think")
		State.QUEUE:
			var desk := flow.shop.furnishing.first("counter")
			body.face(flow.shop.to_global(Vector3(desk.x, 0, desk.z)))
		State.LEAVING:
			state = State.GONE


func _look_next() -> void:
	if _plan.is_empty():
		if basket.is_empty():
			_leave(false)
		else:
			state = State.QUEUE
			flow.join_queue(self)
		return
	state = State.BROWSING
	var f: ShelfFixture = _plan[0][0]
	var spread := (f.to_local(f.spot(_plan[0][1])).x) * 0.7
	var side := f.global_basis.x * spread
	_go([] as Array[Vector3], f.stand + flow.shop.global_basis.inverse() * side)


func _decide() -> void:
	var step: Array = _plan.pop_front()
	var f: ShelfFixture = step[0]
	var s := f.slots[step[1]]
	if s == null or not f.enabled:
		if basket.is_empty() and _plan.is_empty():
			say("Sold out already?" if remarks.is_empty() else remarks[0])
			mood -= 0.12
		_look_next()
		return
	var res := flow.judge(type, s, purse - bill, flow.rng, temper, f.allure(s))
	if res.n > 0:
		var got := f.take(step[1], res.n)
		bill += res.price * got.count
		_carry(got.id)
		for b in basket:
			if b.can_merge(got):
				b.absorb(got)
		if got.count > 0:
			basket.append(got)
		mood += res.mood
		body.play_gesture(&"reach")
		flow.shop.game.sound(&"pickup", body.global_position, -6.0)
	elif res.say != "":
		say(res.say)
		flow.shop.game.book.turned[res.say] = flow.shop.game.book.turned.get(res.say, 0) + 1
		remarks.append(res.say)
		mood += res.mood
	_look_next()


func _carry(id: StringName) -> void:
	if _parcel:
		_parcel.queue_free()
	_parcel = Items.model(id)
	var big := ShelfFixture.size_of(id)
	_parcel.scale = Vector3.ONE * minf(1.0, 0.34 / maxf(big.x, maxf(big.y, big.z)))
	_parcel.position = Vector3(0, 1.0, 0.3)
	var holder: Node3D = body.get("_model") if body.get("_model") is Node3D else body
	holder.add_child(_parcel)


func queue_to(i: int) -> void:
	if place != i:
		place = i
		_go([] as Array[Vector3], flow.shop.layout.queue[mini(i, flow.shop.layout.queue.size() - 1)])


## Takes the money. `served` = the player stood at the counter.
func pay(served: bool) -> void:
	var book := flow.shop.game.book
	mood += 0.16 if served else -0.02
	mood -= clampf(waited / patience, 0.0, 1.0) * 0.16
	mood = clampf(mood, 0.0, 1.0)
	var tip := 0
	if served and mood > 0.75 and flow.rng.randf() < 0.5:
		tip = maxi(roundi(bill * 0.08), 1)
	var left := bill
	for i in basket.size():
		var s := basket[i]
		var part := left if i == basket.size() - 1 else mini(book.asking(s) * s.count, left)
		left -= part
		book.record_sale(s, part, tip if i == 0 else 0, title, type)
	purse -= bill + tip
	book.record_visit(mood, true)
	book.remember(title, body.look_seed, type, temper, mood, bill, String(basket[0].id))
	var what := ", ".join(basket.map(func(s: ItemStack) -> String: return "%d x %s" % [s.count, s.title().to_lower()]))
	book.note("%s (%s) bought %s for %d." % [title, CustomerTypes.called(type, temper).to_lower(), what, bill])
	flow.shop.game.sound(&"coins", flow.shop.to_global(flow.shop.layout.queue[0] + Vector3.UP))
	flow.shop.game.ui.sale(bill + tip)
	say("A fine shop!" if mood > 0.78 else ("Thank you." if mood > 0.45 else "Hm."))
	body.play_gesture(&"nod")
	basket.clear()
	_leave(true)


func _leave(bought: bool) -> void:
	if state == State.LEAVING:
		return
	if not bought:
		flow.shop.game.book.record_visit(clampf(mood - 0.2, 0.0, 1.0), false)
		var why := remarks[0] if not remarks.is_empty() else "Nothing suited."
		if not guest.is_empty():
			flow.shop.game.book.remember(title, body.look_seed, type, temper, clampf(mood - 0.2, 0.0, 1.0), 0, "")
		if _say_time <= 0.0:
			say(why)
		flow.shop.game.book.note("%s (%s) left with nothing. \"%s\"" % [title, CustomerTypes.called(type, temper).to_lower(), why])
	flow.leave_queue(self)
	state = State.LEAVING
	_path = flow.shop.layout.path(at(), ShopLayout.DOOR + Vector3(0, 0, 1.4))
	_path.append(Vector3(0, 0, 8.2))
	_next_point()


func give_up() -> void:
	flow.return_goods(basket)
	basket.clear()
	if _parcel:
		_parcel.queue_free()
		_parcel = null
	remarks.append("Is nobody working here?")
	mood = 0.05
	_leave(false)


func _process(delta: float) -> void:
	if _say_time > 0.0:
		_say_time -= delta
		_say.modulate.a = clampf(_say_time, 0.0, 1.0)
		_say.outline_modulate.a = _say.modulate.a * 0.8
	if state == State.LOOKING:
		_timer -= delta
		if _timer <= 0.0:
			_decide()
	elif state == State.QUEUE:
		if place == 0 and _standing:
			waited += delta
	if state in [State.COMING, State.BROWSING, State.LEAVING] or (state == State.QUEUE and not _standing):
		# Somebody stands in the way for good: carry on from the next point.
		_stuck = _stuck + delta if body.global_position.distance_to(_last) < 0.25 * delta else 0.0
		_last = body.global_position
		if _stuck > 4.0:
			_stuck = 0.0
			_next_point()
