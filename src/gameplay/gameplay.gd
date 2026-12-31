class_name Gameplay
extends Node3D
## Everything the player does besides moving: goods, pack, shop, kitchen, foraging. One child of World.
## The same node serves the home and an expedition. Shop, production and buildings only exist in the scene at home;
## away their data rests in Session.save_data.home. World calls setup() and the three pairs of save functions; other systems use drop_item(), collect() and sound().

signal pack_changed

const PACK_SIZE := {base = 60.0, pack_2 = 95.0, pack_3 = 140.0}
const EASY_LOAD := {base = 24.0, pack_2 = 34.0, pack_3 = 48.0}   ## Kilograms carried without slowing down.

var world: World
var pack := Inventory.new("Pack", 60.0)
var hands: ItemStack                    ## A heavy thing carried in both arms.
var book := ShopBook.new()
var clues: Dictionary[StringName, Array] = {}  ## Dish not known yet -> parts of its recipe that were worked out.
var known: Dictionary[StringName, bool] = {}   ## Recipes in the book.
var cooked: Dictionary[StringName, int] = {}   ## Dishes made, and best quality below.
var best: Dictionary[StringName, float] = {}
var shop := Shop.new()
var forage := Forage.new()
var loot := Loot.new()
var lumber := Lumber.new()
var fishing := Fishing.new()
var alchemy := AlchemyBook.new()
var production := Production.new()
var sites := WorkSites.new()
var tonics := Tonics.new()
var chart := Chart.new()
var boats := Boats.new()
var outposts := Outposts.new()
var contracts := Contracts.new()
var property := Property.new()
var goals := Goals.new()
var journeys := ExpeditionBook.new()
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
	var home: Array[Node] = [shop, property, production, sites]
	var both: Array[Node] = [forage, loot, lumber, fishing, tonics, chart, boats, outposts, contracts, goals, interactor, ui]
	for n in (home + both) if w.at_home else both:
		add_child(n)
	ui.setup(self)
	alchemy.setup(self)
	if w.at_home:
		shop.setup(self)
		production.setup(self)
		sites.setup(self)
		property.setup(self)
	tonics.setup(self)
	forage.setup(self)
	loot.setup(self)
	lumber.setup(self)
	pack_changed.connect(_wear)
	fishing.setup(self)
	chart.setup(self)
	boats.setup(self)
	outposts.setup(self)
	contracts.setup(self)
	goals.setup(self)
	world.creatures.creature_died.connect(_on_beast_died)
	interactor.setup(world.player, world.rig, fishing.act)
	interactor.prompt_changed.connect(ui.show_prompt)
	interactor.hold_progress.connect(ui.show_hold)
	pack.changed.connect(_update_load)
	book.changed.connect(_apply_upgrades)
	book.ranked_up.connect(func(r: int) -> void: world.hud.announce(ShopBook.RANKS[r], "Your shop's name travels further"))


func _exit_tree() -> void:
	for n: Node in [shop, property, production, sites]:   # Never entered the tree on an expedition.
		if n.get_parent() == null:
			n.free()


## A new game starts with next to nothing: enough for one pot of stew and two rows on a shelf.
func start_new() -> void:
	for e: Array in [[&"rabbit_meat", 2], [&"greycap", 3], [&"carrot", 4], [&"wild_onion", 2], [&"egg", 3], [&"water", 3], [&"salt", 1]]:
		shop.pantry.add(ItemStack.make(e[0], e[1], 0.5))
	for e: Array in [[&"firewood", 4], [&"candle", 2], [&"bandage", 2], [&"lantern_oil", 1]]:
		shop.storage.add(ItemStack.make(e[0], e[1], 0.45))
	if not shop.fixtures.is_empty():   # Tests can open an expedition with no home behind it.
		shop.fixtures[0].put(0, ItemStack.make(&"candle", 4, 0.45))
		shop.fixtures[0].put(4, ItemStack.make(&"apple", 3, 0.5))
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
		Gear.apply(self)
	if _age > 0.25:
		_tick_goods(_age)
		_age = 0.0
	if world.at_home:
		shop.advance(delta, dh)
		production.advance(dh)
	while _last_day < world.env.day:   # Several at once after a long expedition.
		_last_day += 1
		_morning(_last_day)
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
	if world.at_home:
		shop.age(hours)
	for p in production.works.values():
		if not p.shared():
			p.input.age(hours)
			p.output.age(hours)
	boats.age(hours)
	if cart:
		cart.cargo.age(hours)
	for d in _drops:
		if is_instance_valid(d):
			d.stack.age(hours)


func _morning(day: int) -> void:
	book.new_day(day, rng)
	contracts.morning(day)
	outposts.morning(day)
	if world.at_home:
		production.morning(day)
		shop.deliver()
		property.morning(day)
	ui.refresh()


func _apply_upgrades() -> void:
	pack.max_bulk = PACK_SIZE[_pack_level()]
	if world.at_home:
		shop.apply_upgrades()
	if book.has(&"handcart") and cart == null:
		cart = Handcart.new()
		add_child(cart)
		cart.setup(self)
		var by := shop.to_global(Vector3(7.6, 0, 4.5)) if world.at_home else world.away.spawn_point() + Vector3(2.2, 0, 0)
		cart.place(by, world.data.settlement_rot)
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


## Blades and armour in the pack count by themselves.
func _wear() -> void:
	var g := Arms.best(pack.stacks)
	world.player.combat.strength = g.x
	world.player.cover = g.y


func _look_for_beasts() -> void:
	for c in world.creatures.creatures:
		if is_instance_valid(c) and not seen_beasts.has(String(c.def.id)) and c.can_be_hit() and c.global_position.distance_to(world.player.global_position) < maxf(38.0, c.def.height * 13.0) and world.creatures.player_looks_at(c.global_position + Vector3(0, c.def.height * 0.6, 0), maxf(60.0, c.def.height * 13.0)):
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
	elif event.is_action_pressed("build"):
		if not world.at_home:
			world.hud.toast("You can only build on your own land.")
		elif world.player.global_position.distance_to(world.data.settlement) > 95.0:
			world.hud.toast("Go back to your yard to plan buildings.")
		else:
			ui.open_plans()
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
	if s.id == &"brass_astrolabe":
		var hidden: Array = world.data.pois.filter(func(q: Dictionary) -> bool: return q.has("sea") and not chart.knows(q.id))
		if world.at_home or hidden.is_empty():
			world.hud.toast("The needle swings and settles on nothing." if world.at_home else "The chart holds everything it can show.")
			return false
		for q: Dictionary in hidden:
			chart.hear(q.id)
		world.hud.toast("You take a bearing. %d places on the sea floor go onto the chart." % hidden.size())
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
	if s.id == &"brass_astrolabe":
		return "Take a bearing"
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


## Tries ingredients together and notes what belongs in a dish that is not in the book. Returns what was found out.
func taste(things: Array[ItemStack]) -> String:
	var best_r: RecipeDef = null
	var found: Array[int] = []
	for r: RecipeDef in Recipes.all().values():
		if known.has(r.id):
			continue
		var fits: Array[int] = []
		for i in r.need.size():
			if not i in clues.get(r.id, []) and things.any(func(s: ItemStack) -> bool: return s.id != &"water" and RecipeDef.fits(r.need[i], s.id)):
				fits.append(i)
		if fits.size() > found.size():
			found = fits
			best_r = r
	if best_r == null:
		return "Nothing you did not know. It belongs in dishes you can make already, or in none."
	var have: Array = clues.get(best_r.id, [])
	have.append_array(found)
	clues[best_r.id] = have
	var where := String(RecipeDef.VESSEL_NAMES[String(best_r.vessel)]).to_lower()
	var left := best_r.need.filter(func(p: Dictionary) -> bool: return not best_r.need.find(p) in have and p.any != ["water"]).size()
	if left == 0:
		clues.erase(best_r.id)
		learn(best_r.id)
		return "That is it. You write down: %s." % best_r.title.to_lower()
	return "There is a dish for the %s in this: %s. %d more to find." % [where, ", ".join(found.map(func(i: int) -> String: return RecipeDef.part_text(best_r.need[i]))), left]


func note_cooked(id: StringName, n: int, quality: float) -> void:
	cooked[id] = cooked.get(id, 0) + n
	best[id] = maxf(best.get(id, 0.0), quality)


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

## What goes with the player, at home and away.
func carried_to_dict() -> Dictionary:
	var d := {pack = pack.to_dict(), book = book.to_dict(), known = known.keys(), clues = clues.duplicate(true), cooked = cooked.duplicate(), best = best.duplicate(), alchemy = alchemy.to_dict(), tonics = tonics.to_dict(),
		contracts = contracts.to_dict(), goals = goals.to_dict(), tally = tally.duplicate(), beasts = beasts.duplicate(), seen_beasts = seen_beasts.keys(), hours = _hours, journeys = journeys.to_dict()}
	if hands:
		d.hands = hands.to_dict()
	if cart:
		d.cart = cart.cargo.to_dict()
	return d


func carried_from_dict(d: Dictionary) -> void:
	book.from_dict(d.get("book", {}))
	pack.from_dict(d.get("pack", {}))
	for k: String in d.get("known", []):
		if Recipes.of(StringName(k)):
			known[StringName(k)] = true
	for k: String in d.get("clues", {}):
		if Recipes.of(StringName(k)):
			clues[StringName(k)] = d.clues[k].map(func(i: Variant) -> int: return int(i))
	for k: String in d.get("cooked", {}):
		cooked[StringName(k)] = int(d.cooked[k])
	for k: String in d.get("best", {}):
		best[StringName(k)] = d.best[k]
	alchemy.from_dict(d.get("alchemy", {}))
	tonics.from_dict(d.get("tonics", {}))
	contracts.from_dict(d.get("contracts", {}))
	goals.from_dict(d.get("goals", {}))
	journeys.from_dict(d.get("journeys", {}))
	for k: String in d.get("tally", {}):
		tally[k] = int(d.tally[k])
	for k: String in d.get("beasts", {}):
		beasts[k] = int(d.beasts[k])
	for k: String in d.get("seen_beasts", []):
		seen_beasts[k] = true
	_apply_upgrades()
	if d.has("hands"):
		var s := ItemStack.from_dict(d.hands)
		if s:
			set_hands(s)
	if d.has("cart") and cart:
		cart.cargo.from_dict(d.cart)


## The property: stands still while the player is away and catches up on the hours when they return.
func home_to_dict() -> Dictionary:
	return {shop = shop.to_dict(), property = property.to_dict(), production = production.to_dict(), hours = _hours, day = _last_day}


func home_from_dict(d: Dictionary) -> void:
	production.from_dict(d.get("production", {}))
	property.from_dict(d.get("property", {}))   # Before the shop: the buildings decide how much fits into the store.
	shop.from_dict(d.get("shop", {}))
	_apply_upgrades()
	if contracts.offers.is_empty() and contracts.taken.is_empty():
		contracts.morning(world.env.day)
	if d.has("hours"):
		_hours = d.hours
		_last_day = int(d.day)


## The ground the player is on: what was taken, dropped and seen there.
func land_to_dict() -> Dictionary:
	var d := {forage = forage.taken.duplicate(), loot = loot.taken.keys(), chart = chart.to_dict(), boats = boats.to_dict(), outposts = outposts.to_dict(), drops = []}
	if cart:
		d.cart = {x = cart.position.x, z = cart.position.z, yaw = cart.rotation.y}
	for p in _drops:
		if is_instance_valid(p) and p.stack.count > 0:
			d.drops.append({x = p.position.x, y = p.position.y, z = p.position.z, s = p.stack.to_dict()})
	return d


func land_from_dict(d: Dictionary) -> void:
	for k: String in d.get("forage", {}):
		forage.taken[k] = int(d.forage[k])
	for k: String in d.get("loot", []):
		loot.taken[k] = true
	chart.from_dict(d.get("chart", {}))
	boats.from_dict(d.get("boats", {}))
	outposts.from_dict(d.get("outposts", {}))
	if d.has("cart") and cart and not Session.arriving:
		cart.place(Vector3(d.cart.x, 0, d.cart.z), d.cart.yaw)
	for e: Dictionary in d.get("drops", []):
		var s := ItemStack.from_dict(e.s)
		if s:
			drop_stack(s, Vector3(e.x, e.y, e.z), true)
