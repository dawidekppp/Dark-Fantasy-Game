class_name Gameplay
extends Node3D
## Everything the player does besides moving: goods, pack, shop, kitchen, foraging. One child of World.
## World calls setup(), to_dict() and from_dict(); other systems use drop_item(), collect() and sound().

signal pack_changed

const PACK_SIZE := {base = 60.0, pack_2 = 95.0, pack_3 = 140.0}
const EASY_LOAD := {base = 24.0, pack_2 = 34.0, pack_3 = 48.0}   ## Kilograms carried without slowing down.

var world: World
var pack := Inventory.new("Pack", 60.0)
var hands: ItemStack                    ## A heavy thing carried in both arms.
var book := ShopBook.new()
var known: Dictionary[StringName, bool] = {}   ## Recipes in the book.
var cooked: Dictionary[StringName, int] = {}   ## Dishes made, and best quality below.
var best: Dictionary[StringName, float] = {}
var shop := Shop.new()
var forage := Forage.new()
var loot := Loot.new()
var fishing := Fishing.new()
var alchemy := AlchemyBook.new()
var production := Production.new()
var sites := WorkSites.new()
var tonics := Tonics.new()
var chart := Chart.new()
var boats := Boats.new()
var outposts := Outposts.new()
var contracts := Contracts.new()
var projects := Projects.new()
var goals := Goals.new()
var tally: Dictionary[String, int] = {}        ## Counters for goals: gathered, kills, traded, ...
var beasts: Dictionary[String, int] = {}       ## Species -> brought down by the player.
var seen_beasts: Dictionary[String, bool] = {}
var interactor := Interactor.new()
var ui := GameUi.new()
var cart: Handcart
var rng := RandomNumberGenerator.new()

var _drops: Array[Pickup] = []
var _hands_model: Node3D
var _hours := -1.0
var _age := 0.0
var _look := 3.0
var _last_day := -1
var _night := false
var _sounds: Dictionary[StringName, AudioStream] = {}


func setup(w: World) -> void:
	world = w
	rng.randomize()
	for r in Recipes.all().values():
		if r.known:
			known[r.id] = true
	for n: Node in [shop, forage, loot, fishing, production, sites, tonics, chart, boats, outposts, projects, contracts, goals, interactor, ui]:
		add_child(n)
	ui.setup(self)
	alchemy.setup(self)
	shop.setup(self)
	production.setup(self)
	sites.setup(self)
	tonics.setup(self)
	forage.setup(self)
	loot.setup(self)
	fishing.setup(self)
	chart.setup(self)
	boats.setup(self)
	outposts.setup(self)
	projects.setup(self)
	contracts.setup(self)
	goals.setup(self)
	world.creatures.creature_died.connect(_on_beast_died)
	interactor.setup(world.player, world.rig, fishing.act)
	interactor.prompt_changed.connect(ui.show_prompt)
	interactor.hold_progress.connect(ui.show_hold)
	pack.changed.connect(_update_load)
	book.changed.connect(_apply_upgrades)
	book.ranked_up.connect(func(r: int) -> void: world.hud.announce(ShopBook.RANKS[r], "Your shop's name travels further"))
	_wells()


## A new game starts with a little of everything, so the first evening already has something to do.
func start_new() -> void:
	for e: Array in [[&"rabbit_meat", 2], [&"greycap", 4], [&"carrot", 4], [&"wild_onion", 3], [&"sage", 2], [&"egg", 6], [&"flour", 4], [&"water", 3], [&"salt", 2], [&"grain", 4]]:
		shop.pantry.add(ItemStack.make(e[0], e[1], 0.5))
	for e: Array in [[&"firewood", 6], [&"candle", 6], [&"rope", 2], [&"bandage", 4], [&"lantern_oil", 3]]:
		shop.storage.add(ItemStack.make(e[0], e[1], 0.45))
	shop.fixtures[0].put(0, ItemStack.make(&"candle", 4, 0.45))
	shop.fixtures[0].put(4, ItemStack.make(&"bread", 3, 0.5))
	book.new_day(1, rng)
	contracts.morning(1)


func is_night() -> bool:
	return world.env.hour > 20.0 or world.env.hour < 5.5


func _process(delta: float) -> void:
	if world == null or not world.ready_to_play:
		return
	var now := world.env.day * 24.0 + world.env.hour
	if _hours < 0.0:
		_hours = now
		_last_day = world.env.day
	var dh := maxf(now - _hours, 0.0)
	_hours = now
	_age += dh
	_look -= delta
	if _look <= 0.0:
		_look = 1.5
		_look_for_beasts()
	if _age > 0.25:
		_tick_goods(_age)
		_age = 0.0
	shop.advance(delta, dh)
	production.advance(dh)
	if world.env.day != _last_day:
		_last_day = world.env.day
		_morning()
	if is_night() != _night:
		_night = not _night
		get_tree().set_group("night_plants", "visible", _night)
	var p := world.player
	var f := 1.0
	if hands:
		f = 0.62
	elif cart and cart.pulled:
		f = cart.drag()
	p.load_factor = f * _load_factor()


func _load_factor() -> float:
	var w: float = pack.weight() - EASY_LOAD[_pack_level()]
	return 1.0 if w <= 0.0 else lerpf(1.0, 0.5, clampf(w / 45.0, 0.0, 1.0))


func _pack_level() -> String:
	return "pack_3" if book.has(&"pack_3") else ("pack_2" if book.has(&"pack_2") else "base")


func _tick_goods(hours: float) -> void:
	pack.age(hours)
	shop.age(hours)
	for p in production.works.values():
		if p.id != "kitchen":
			p.input.age(hours)
			p.output.age(hours)
	boats.age(hours)
	if cart:
		cart.cargo.age(hours)
	for d in _drops:
		if is_instance_valid(d):
			d.stack.age(hours)


func _morning() -> void:
	book.new_day(world.env.day, rng)
	production.morning(world.env.day)
	shop.deliver()
	projects.morning(world.env.day)
	outposts.morning(world.env.day)
	contracts.morning(world.env.day)
	ui.refresh()


func _apply_upgrades() -> void:
	pack.max_bulk = PACK_SIZE[_pack_level()]
	shop.apply_upgrades()
	if book.has(&"handcart") and cart == null:
		cart = Handcart.new()
		add_child(cart)
		cart.setup(self)
		cart.place(shop.to_global(Vector3(7.6, 0, 4.5)), shop.global_rotation.y)
	_update_load()


func _update_load() -> void:
	pack_changed.emit()


# ---------------------------------------------------------------- counters

func count(key: String, n := 1) -> void:
	tally[key] = tally.get(key, 0) + n


## Money from anywhere but the counter.
func earn(coins: int) -> void:
	book.money += coins
	book.today().income += coins
	book.changed.emit()


func _on_beast_died(c: Creature) -> void:
	if c.global_position.distance_to(world.player.global_position) < 45.0:
		beasts[String(c.def.id)] = beasts.get(String(c.def.id), 0) + 1
		count("kills")


func _look_for_beasts() -> void:
	for c in world.creatures.creatures:
		if is_instance_valid(c) and not seen_beasts.has(String(c.def.id)) and c.global_position.distance_to(world.player.global_position) < 38.0 and world.creatures.player_looks_at(c.global_position + Vector3(0, c.def.height * 0.6, 0)):
			seen_beasts[String(c.def.id)] = true
			ui.notice("%s, noted in your journal" % c.def.title)
	for h: Herd in world.creatures._herds.values():
		for b in h.birds:
			if is_instance_valid(b) and not seen_beasts.has(String(h.def.id)) and b.global_position.distance_to(world.player.global_position) < 38.0:
				seen_beasts[String(h.def.id)] = true


# ---------------------------------------------------------------- goods

func hands_free() -> bool:
	return hands == null and not (cart and cart.pulled)


## Puts goods into the pack. What does not fit stays in `s`.
func collect(s: ItemStack, quiet := false) -> int:
	if s.def().two_handed:
		return 1 if lift(s) else 0
	var title := s.title()
	var n := pack.add(s)
	if n > 0:
		sound(&"pickup")
		if not quiet:
			ui.notice("%s%s" % [title, " x%d" % n if n > 1 else ""], s.id)
	if s.count > 0 and not quiet:
		world.hud.toast("Your pack is full.")
	return n


## Takes a heavy object into both arms.
func lift(s: ItemStack) -> bool:
	if not hands_free():
		world.hud.toast("Your hands are full.")
		return false
	set_hands(s.copy(1))
	s.count -= 1
	world.hud.toast("You lift it with both arms. %s puts it down." % Settings.key_name("drop"))
	return true


func set_hands(s: ItemStack) -> void:
	hands = s
	if _hands_model:
		_hands_model.queue_free()
		_hands_model = null
	if s:
		_hands_model = Items.model(s.id)
		_hands_model.position = Vector3(0, 0.92, 0.38)
		world.player.hold_model().add_child(_hands_model)
	world.player.arms_full = s != null
	pack_changed.emit()


## Public entry for other systems, for example creature drops.
func drop_item(id: StringName, count: int, at: Vector3, quality := 0.5) -> Pickup:
	return drop_stack(ItemStack.make(id, count, quality), at)


func drop_stack(s: ItemStack, at: Vector3, exact := false) -> Pickup:
	var p := Pickup.create(self, s, 1.0)
	p.position = at
	if not exact:
		p.position += Vector3(rng.randf_range(-0.5, 0.5), 0, rng.randf_range(-0.5, 0.5))
		var q := PhysicsRayQueryParameters3D.create(p.position + Vector3(0, 1.4, 0), p.position - Vector3(0, 6, 0), 1, [world.player.get_rid()])
		var hit := get_world_3d().direct_space_state.intersect_ray(q)
		p.position.y = hit.position.y if hit else world.data.height_at(p.position.x, p.position.z)
	p.rotation.y = rng.randf() * TAU
	add_child(p)
	_drops.append(p)
	p.taken.connect(func() -> void: _drops.erase(p))
	return p


func _unhandled_input(event: InputEvent) -> void:
	if world == null or not world.ready_to_play or not world.player.controls_enabled:
		return
	if event.is_action_pressed("drop"):
		if hands:
			drop_stack(hands, world.player.global_position + Basis(Vector3.UP, world.player.facing()) * Vector3(0, 0, 0.8))
			set_hands(null)
		elif cart and cart.pulled:
			cart.set_pulled(false)
	elif event.is_action_pressed("inventory"):
		ui.open_pack()
	elif event.is_action_pressed("recipes"):
		ui.open_recipes()
	elif event.is_action_pressed("journal"):
		ui.open_chronicle()
	else:
		return
	get_viewport().set_input_as_handled()


## Eat, drink, dress a wound or read. Returns false when the item has no use in the field.
func use_item(s: ItemStack) -> bool:
	var d := s.def()
	var p := world.player
	if s.id == &"recipe_page":
		var unknown := Recipes.all().values().filter(func(r: RecipeDef) -> bool: return not known.has(r.id))
		if unknown.is_empty():
			world.hud.toast("You already know this one.")
			return false
		pack.take(s, 1)
		learn(unknown[rng.randi() % unknown.size()].id)
		return true
	if s.id == &"formula_page":
		if not alchemy.read_page(rng):
			world.hud.toast("There is nothing in it you do not know.")
			return false
		pack.take(s, 1)
		return true
	if Tonics.does(s.id) != "":
		tonics.drink(pack.take(s, 1))
		sound(&"eat")
		return true
	if d.food in [&"dish", &"drink", &"berry", &"fruit"]:
		var q := s.quality * s.freshness_factor()
		pack.take(s, 1)
		if s.fresh <= 0.0:
			p.hurt(8.0, "Spoiled food")
			world.hud.toast("That was a mistake.")
			return true
		var strength := clampf(d.value * 0.55, 4.0, 60.0) * (0.6 + q)
		p.health = minf(p.health + strength * (0.5 if d.food == &"drink" else 1.0), 100.0)
		p.stamina = minf(p.stamina + strength * 2.0, 100.0)
		sound(&"eat")
		return true
	if d.category == &"medicine":
		pack.take(s, 1)
		p.health = minf(p.health + d.value * 1.1 * (0.7 + s.quality * 0.6), 100.0)
		return true
	return false


func can_use(s: ItemStack) -> String:
	var d := s.def()
	if s.id in [&"recipe_page", &"formula_page"]:
		return "Read"
	if Tonics.does(s.id) != "":
		return "Drink"
	if s.id == &"murky_mixture":
		return ""
	if d.category == &"medicine":
		return "Use"
	return {dish = "Eat", drink = "Drink", berry = "Eat", fruit = "Eat"}.get(String(d.food), "")


func learn(id: StringName) -> void:
	if known.has(id):
		return
	known[id] = true
	sound(&"page")
	world.hud.announce(Recipes.of(id).title, "A new recipe for the book")


func note_cooked(id: StringName, n: int, quality: float) -> void:
	cooked[id] = cooked.get(id, 0) + n
	best[id] = maxf(best.get(id, 0.0), quality)


func _wells() -> void:
	var at := Vector3(world.data.settlement.x, world.data.height_at(world.data.settlement.x, world.data.settlement.z), world.data.settlement.z)
	var h := Hotspot.make(self, Vector3(2.4, 1.8, 2.4), Vector3(0, 0.9, 0), func() -> String: return "Draw water", func() -> void:
		var s := ItemStack.make(&"water", 3, 0.6)
		sound(&"splash", at)
		collect(s))
	h.position = at
	h.hold = 0.9


# ---------------------------------------------------------------- sound

func sound(id: StringName, at := Vector3.INF, db := 0.0) -> void:
	if not _sounds.has(id):
		var path := "res://assets/audio/shop/%s.wav" % id
		_sounds[id] = load(path) if ResourceLoader.exists(path) else null
	if _sounds[id] == null:
		return
	if at == Vector3.INF:
		var a := AudioStreamPlayer.new()
		a.bus = "Effects"
		a.stream = _sounds[id]
		a.volume_db = db
		a.pitch_scale = rng.randf_range(0.94, 1.06)
		add_child(a)
		a.finished.connect(a.queue_free)
		a.play()
	else:
		var a := AudioStreamPlayer3D.new()
		a.bus = "Effects"
		a.stream = _sounds[id]
		a.volume_db = db
		a.pitch_scale = rng.randf_range(0.94, 1.06)
		a.unit_size = 5.0
		add_child(a)
		a.global_position = at
		a.finished.connect(a.queue_free)
		a.play()


# ---------------------------------------------------------------- saving

func to_dict() -> Dictionary:
	var d := {pack = pack.to_dict(), book = book.to_dict(), shop = shop.to_dict(), known = known.keys(), cooked = cooked.duplicate(), best = best.duplicate(), forage = forage.taken.duplicate(), loot = loot.taken.keys()}
	if hands:
		d.hands = hands.to_dict()
	if cart:
		d.cart = cart.to_dict()
	d.production = production.to_dict()
	d.alchemy = alchemy.to_dict()
	d.tonics = tonics.to_dict()
	d.chart = chart.to_dict()
	d.boats = boats.to_dict()
	d.outposts = outposts.to_dict()
	d.projects = projects.to_dict()
	d.contracts = contracts.to_dict()
	d.goals = goals.to_dict()
	d.tally = tally.duplicate()
	d.beasts = beasts.duplicate()
	d.seen_beasts = seen_beasts.keys()
	d.drops = []
	for p in _drops:
		if is_instance_valid(p) and p.stack.count > 0:
			d.drops.append({x = p.position.x, y = p.position.y, z = p.position.z, s = p.stack.to_dict()})
	return d


func from_dict(d: Dictionary) -> void:
	book.from_dict(d.get("book", {}))
	pack.from_dict(d.get("pack", {}))
	shop.from_dict(d.get("shop", {}))
	for k: String in d.get("known", []):
		if Recipes.of(StringName(k)):
			known[StringName(k)] = true
	for k: String in d.get("cooked", {}):
		cooked[StringName(k)] = int(d.cooked[k])
	for k: String in d.get("best", {}):
		best[StringName(k)] = d.best[k]
	for k: String in d.get("forage", {}):
		forage.taken[k] = int(d.forage[k])
	for k: String in d.get("loot", []):
		loot.taken[k] = true
	production.from_dict(d.get("production", {}))   # Saves before 0.3.0 have none of these three.
	alchemy.from_dict(d.get("alchemy", {}))
	tonics.from_dict(d.get("tonics", {}))
	chart.from_dict(d.get("chart", {}))              # Saves before 0.4.0 have none of these.
	boats.from_dict(d.get("boats", {}))
	outposts.from_dict(d.get("outposts", {}))
	projects.from_dict(d.get("projects", {}))
	contracts.from_dict(d.get("contracts", {}))
	goals.from_dict(d.get("goals", {}))
	for k: String in d.get("tally", {}):
		tally[k] = int(d.tally[k])
	for k: String in d.get("beasts", {}):
		beasts[k] = int(d.beasts[k])
	for k: String in d.get("seen_beasts", []):
		seen_beasts[k] = true
	if contracts.offers.is_empty() and contracts.taken.is_empty():
		contracts.morning(world.env.day)
	_apply_upgrades()
	if d.has("hands"):
		var s := ItemStack.from_dict(d.hands)
		if s:
			set_hands(s)
	if d.has("cart") and cart:
		cart.cargo.from_dict(d.cart.cargo)
		cart.place(Vector3(d.cart.x, 0, d.cart.z), d.cart.yaw)
	for e: Dictionary in d.get("drops", []):
		var s := ItemStack.from_dict(e.s)
		if s:
			drop_stack(s, Vector3(e.x, e.y, e.z), true)
