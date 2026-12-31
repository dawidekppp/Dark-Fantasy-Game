class_name CustomerFlow
extends Node3D
## Sends customers, keeps the queue, and runs the trade on paper while the player is far away.

const OPEN_FROM := 7.0
const OPEN_TO := 20.0
const BOX_AFTER := 13.0            ## Seconds until a customer uses the coin box when nobody serves.

var shop: Shop
var rng := RandomNumberGenerator.new()
var people: Array[Customer] = []
var queue: Array[Customer] = []
var _next := 6.0
var _away := 0.0
var _near := false


func setup(s: Shop) -> void:
	shop = s
	rng.randomize()


func ground_height(p: Vector3) -> float:
	var l := shop.to_local(p)
	var f := shop.layout.floor_at(l)
	return shop.global_position.y + f if f > 0.0 else shop.game.world.data.height_at(p.x, p.z)


func is_trading() -> bool:
	var h := shop.game.world.env.hour
	return shop.game.book.is_open and h >= OPEN_FROM and h < closing_hour()


## Guest rooms bring in people who would otherwise only come to a better known shop.
func fame() -> int:
	return mini(shop.game.book.rank() + (1 if shop.game.property.has("guests") else 0), ShopBook.RANKS.size() - 1)


func closing_hour() -> float:
	return 22.0 if shop.game.property.has("lamps") else OPEN_TO


## Real seconds between two customers. A lonely hut sees a handful of people a day; name, goods, a pretty place and
## what was built for travellers bring more.
func interval() -> float:
	var game := shop.game
	var t := 92.0 / (1.0 + game.book.rank() * 0.65)
	t *= lerpf(1.5, 0.75, clampf(shop.stock_kinds() / 12.0, 0.0, 1.0))
	t *= lerpf(1.1, 0.65, game.property.charm())
	if game.property.has("beacon"):   # The light brings people from the sea.
		t /= 1.16
	if game.property.has("market"):
		t *= 0.8
	elif game.world.env.state.rain > 0.3:
		t *= 1.4
	return t


## Somebody can come in now.
func has_room() -> bool:
	return is_trading() and _near and people.size() < [4, 6, 7][shop.layout.tier] + (1 if shop.game.book.has(&"fittings") else 0)


func advance(delta: float, dh: float, near: bool) -> void:
	_near = near
	for c: Customer in people.duplicate():
		if c.state == Customer.State.GONE or not near:
			if not near and not c.basket.is_empty():
				c.pay(false)
			elif not near and c.state != Customer.State.LEAVING and c.state != Customer.State.GONE:
				c._leave(false)
			leave_queue(c)
			people.erase(c)
			c.let_go(near)
	if not is_trading():
		_next = minf(_next, 8.0)
		_away = 0.0
		return
	if dh > 0.5 or not near:   # Hours slept through or spent far away: the coin box keeps working, a bit worse.
		_away += dh * 60.0
		var step := interval() * (1.15 if shop.game.production.staff().any(func(w: Worker) -> bool: return w.trade == "cashier") else 1.7)
		while _away > step:
			_away -= step
			quick_visit()
		return
	_next -= delta
	if _next <= 0.0:
		_next = interval() * rng.randf_range(0.6, 1.4)
		if has_room():
			var g := shop.game.book.guest_for_today(rng) if rng.randf() < 0.3 else {}
			if g.is_empty():
				shop.game.world.townsfolk.send("buy", CustomerTypes.pick(rng, fame()))
			else:
				g.last = int(shop.game.book.now.x)   # One visit a day.
				shop.game.world.townsfolk.send("buy", g.type, Townsfolk.FAR, int(g.seed))


## A traveller has reached the path to the door. `after` runs when they are outside again.
func receive(body: Villager, kind: String, after: Callable) -> Customer:
	var c := Customer.new()
	add_child(c)
	c.setup(self, kind, rng, body, after)
	people.append(c)
	return c


## For tests and pictures: somebody who stands at the end of the path already.
func send(kind := "", face := -1) -> Customer:
	var type := kind if kind != "" else CustomerTypes.pick(rng, fame())
	var body := Villager.create(face if face >= 0 else rng.randi(), StringName(CustomerTypes.all()[type].role))
	add_child(body)
	var p := shop.to_global(Vector3(0, 0, 9.5))
	p.y = ground_height(p)
	body.global_position = p
	return receive(body, type, body.queue_free)


## The shop is rebuilt: goods go back, people go on their way.
func clear() -> void:
	for c: Customer in people:
		return_goods(c.basket)
		c.let_go(false)
	people.clear()
	queue.clear()


## Shelves worth visiting, best first: at most three places.
func plan_for(type: String, coins: int, temper := "") -> Array[Array]:
	var list: Array[Array] = []
	for f in shop.fixtures:
		if not f.enabled:
			continue
		for i in f.slots.size():
			if f.slots[i]:
				var a := shop.game.book.appeal(f.slots[i], type, temper) * f.allure(f.slots[i])
				if shop.game.book.asking(f.slots[i]) > coins:
					a *= 0.12   # They look at things they can pay for first.
				if a > 0.05:
					list.append([f, i, a * rng.randf_range(0.5, 1.5)])
	list.sort_custom(func(a: Array, b: Array) -> bool: return a[2] > b[2])
	return list.slice(0, rng.randi_range(2, 3))


## Whether and how much somebody buys. {n, price, say, mood}
func judge(type: String, s: ItemStack, coins: int, r: RandomNumberGenerator, temper := "", allure := 1.0) -> Dictionary:
	var book := shop.game.book
	var price := book.asking(s)
	if s.fresh < 0.25:
		return {n = 0, price = price, say = "That has seen better days.", mood = -0.2}
	if price > coins:
		return {n = 0, price = price, say = "Too rich for my purse.", mood = -0.04}
	var ok := book.acceptance(s, type, temper, allure)
	if r.randf() > ok:
		return {n = 0, price = price, say = "I can get that cheaper." if temper == "thrifty" else "Too dear.", mood = -0.14}
	var want := clampf(book.appeal(s, type, temper) * allure / 4.0, 0.2, 1.2)
	if r.randf() > want:
		return {n = 0, price = price, say = "", mood = 0.0}
	var n := 1
	while n < mini(s.count, 4) and price * (n + 1) <= coins and r.randf() < 0.38 * want:
		n += 1
	return {n = n, price = price, say = "", mood = lerpf(-0.05, 0.16, ok) + (s.quality - 0.4) * 0.35}


static func word_for(k: StringName) -> String:
	if Items.has(k):
		return Items.of(k).title.to_lower()
	return {dish = "warm meals", drink = "drinks", plant = "herbs", herb = "herbs", mushroom = "mushrooms", berry = "berries", medicine = "remedies", material = "raw materials", mineral = "ore or stone", animal = "hides or horn", tool = "tools", trade = "household goods", monster = "monster goods", artifact = "curiosities", vegetable = "vegetables", spice = "spices", dairy = "milk or butter", fruit = "fruit", sweetener = "honey"}.get(String(k), String(k))


## What somebody would have liked most, when the shelves had nothing of it.
func missed(type: String, temper: String) -> StringName:
	var wants: Dictionary = CustomerTypes.all()[type].wants
	var love: Dictionary = CustomerTypes.temper(temper).love
	var from := love if not love.is_empty() else wants
	var keys := from.keys()
	keys.sort_custom(func(a: String, b: String) -> bool: return from[a] > from[b])
	return StringName(String(keys[mini(rng.randi() % 3, keys.size() - 1)]).trim_prefix("#"))


func quick_visit() -> void:
	var type := CustomerTypes.pick(rng, fame())
	var temper := CustomerTypes.pick_temper(rng)
	var purse := CustomerTypes.purse_of(type, temper)
	var coins := rng.randi_range(int(purse.x), int(purse.y))
	var who := CustomerTypes.random_name(rng)
	var bought := false
	var mood := 0.42
	for step in plan_for(type, coins, temper):
		var s: ItemStack = step[0].slots[step[1]]
		if s == null:
			continue
		var res := judge(type, s, coins, rng, temper, step[0].allure(s))
		mood += res.mood
		if res.say != "":
			shop.game.book.turned[res.say] = shop.game.book.turned.get(res.say, 0) + 1
		if res.n > 0:
			var got: ItemStack = step[0].take(step[1], res.n)
			coins -= res.price * got.count
			shop.game.book.record_sale(got, res.price * got.count, 0, who, type)
			bought = true
	shop.game.book.record_visit(clampf(mood, 0.0, 1.0), bought)


# ---------------------------------------------------------------- queue

func join_queue(c: Customer) -> void:
	if c not in queue:
		queue.append(c)
	_order_queue()


func leave_queue(c: Customer) -> void:
	if c in queue:
		queue.erase(c)
		_order_queue()


func _order_queue() -> void:
	for i in queue.size():
		queue[i].queue_to(i)


func _process(_delta: float) -> void:
	if queue.is_empty():
		return
	var c := queue[0]
	if c.waited > BOX_AFTER and rng.randf() < 0.02:
		c.pay(false)
	elif c.waited > c.patience:
		c.give_up()


func waiting() -> bool:
	return not queue.is_empty() and queue[0].waited > 0.0


func serve_prompt() -> String:
	if waiting():
		return "Serve %s   %d coins" % [queue[0].title, queue[0].bill]
	return ""


func serve() -> void:
	if waiting():
		queue[0].pay(true)


func return_goods(goods: Array[ItemStack]) -> void:
	for s in goods:
		for f in shop.fixtures:
			if s.count > 0 and f.enabled:
				for i in f.slots.size():
					if s.count > 0 and f.slots[i] and f.slots[i].id == s.id:
						f.put(i, s)
		if s.count > 0:
			shop.storage.add(s)


func goods_in_hand() -> Array[ItemStack]:
	var out: Array[ItemStack] = []
	for c in people:
		out.append_array(c.basket)
	return out


## The door opens for anybody close to it.
func wants_door() -> bool:
	for c in people:
		if is_instance_valid(c.body) and c.at().distance_to(ShopLayout.DOOR) < 1.7:
			return true
	return false
