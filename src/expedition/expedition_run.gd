class_name ExpeditionRun
extends Node3D
## One stay in an expedition region. Owns the camp with the wagon home, the edge of the map, what lives where, and the
## account of what is brought back. Child of World while the player is away; Session.place says where that is.

const HOLD := 120.0                 ## Litres in the wagon.

var world: World
var game: Gameplay
var place := {}
var hold := Inventory.new("Wagon", HOLD)
var beaten := {}                    ## Dangerous animals brought down on this trip.
var finds := Discoveries.new()
var happenings := Happenings.new()
var _began := -1.0                  ## World hour of arrival.
var _good := Vector3.INF            ## Last spot well inside the map.
var _timer := 0.0
var _leaving := false
var _warned := false


# ---------------------------------------------------------------- leaving and coming back

## Called at home. Fades out, moves the clock and opens the land.
static func depart(g: Gameplay, to: Dictionary) -> void:
	g.ui.close()
	to.hours = float(to.hours) * haste(g)
	to.hold = wagon_room(g)
	to.guided = 3 if "guide" in to.get("provisions", []) else 0
	var maps := g.property.level_of("maps")
	if maps > 0:
		to.guided += 1 + maps
	var w := g.world
	w.player.controls_enabled = false
	g.journeys.left_for(to)
	if g.property.has("moonwell"):   # One mouthful before the road.
		w.player.health = 100.0
		g.tonics.active[&"moon"] = 300.0
	await w.hud.fade(1.0, 0.9, to.name)
	pass_time(w.env, to.hours)
	Session.leave_home(to)


## Litres on the wagon for a journey that starts now.
static func wagon_room(g: Gameplay) -> float:
	return HOLD + (140.0 if "wagon" in g.journeys.provisions else 0.0) + 90.0 * g.property.level_of("stable")


## Fresh horses from the own stable shorten every way.
static func haste(g: Gameplay) -> float:
	return [1.0, 0.7, 0.55, 0.4][g.property.level_of("stable")]


static func pass_time(env: EnvironmentController, hours: float) -> void:
	var h := env.hour + hours
	env.day += int(h / 24.0)
	env.hour = fmod(h, 24.0)


func go_home() -> void:
	if _leaving:
		return
	_leaving = true
	game.ui.close()
	world.player.controls_enabled = false
	var goods := haul()
	var worth := value(goods)
	await world.hud.fade(1.0, 0.9, "The road home")
	pass_time(world.env, place.hours)
	var book := game.journeys
	var shut := Regions.kinds().filter(func(k: String) -> bool: return book.locked(k) != "")
	var deep := book.depth(place.kind)
	var best := int(book.record(place.kind).best)
	book.came_back(place, worth, false)
	game.count("returns")
	Session.return_home({haul = goods.map(func(s: ItemStack) -> Dictionary: return s.to_dict()), beaten = beaten, seen = _seen(), left = unseen(), best = best, tier = place.tier,
		opened = shut.filter(func(k: String) -> bool: return book.locked(k) == ""), deeper = book.depth(place.kind) if book.depth(place.kind) > deep else 0,
		place = place.name, kind = place.kind, hours = hours_out(), worth = worth, goods = hold.to_dict(), text = _summary(goods, worth)})


func _summary(goods: Array[ItemStack], worth: int) -> String:
	if goods.is_empty():
		return "Home again, with empty hands."
	return "Home from %s with goods worth about %d coins.%s" % [place.name, worth, "" if hold.stacks.is_empty() else " The wagon's load is in the delivery crate."]


## Behind a black screen. Half of every stack in the pack is gone, and heavy or priceless single things too.
func on_died() -> void:
	_leaving = true
	game.set_hands(null)
	var kept: bool = "healer" in place.get("provisions", [])
	for inv: Inventory in [] if kept else ([game.pack] as Array[Inventory]) + ([game.cart.cargo] if game.cart and not _cart_at_camp() else [] as Array[Inventory]):
		for s: ItemStack in inv.stacks.duplicate():
			inv.take(s, ceili(s.count * 0.5) if s.count > 1 else (1 if randf() < 0.5 else 0))
	game.tonics.active.clear()
	world.player.revive(100.0 if kept else 60.0)
	pass_time(world.env, float(place.hours) + 5.0)
	game.journeys.came_back(place, 0, true)
	Session.return_home({haul = haul().map(func(s: ItemStack) -> Dictionary: return s.to_dict()), beaten = beaten, seen = _seen(), left = unseen(), hours = hours_out(), worth = value(haul()), tier = place.tier, fell = true, place = place.name, kind = place.kind, goods = hold.to_dict()})


func _cart_at_camp() -> bool:
	return game.cart.global_position.distance_to(spawn_point()) < 45.0


## Called at home after the return: the wagon is unloaded into the delivery crate.
static func unload(g: Gameplay, report: Dictionary) -> void:
	if not report.has("goods"):
		return
	var inv := Inventory.new("", 9999.0)
	inv.from_dict(report.goods)
	for s: ItemStack in inv.stacks.duplicate():
		inv.move_to(g.shop.delivery, s, s.count)


# ---------------------------------------------------------------- account

func haul() -> Array[ItemStack]:
	var out: Array[ItemStack] = []
	out.append_array(game.pack.stacks)
	out.append_array(hold.stacks)
	if game.cart:
		out.append_array(game.cart.cargo.stacks)
	if game.hands:
		out.append(game.hands)
	return out


func value(goods: Array[ItemStack]) -> int:
	var v := 0.0
	for s in goods:
		v += s.unit_value() * s.count
	return roundi(v)


func hours_out() -> float:
	return world.env.day * 24.0 + world.env.hour - _began


func _seen() -> int:
	return world.data.pois.filter(func(p: Dictionary) -> bool: return not p.type in ["lode", "arrival"] and world.places.found.has(p.id)).size()


func unseen() -> int:
	var n := 0
	for p in world.data.pois:
		n += 1 if p.type != "lode" and not p.type in WildPlaces.SECRET and not world.places.found.has(p.id) else 0
	return n


# ---------------------------------------------------------------- called by World

func setup(w: World) -> void:
	world = w
	game = w.gameplay
	place = Session.place
	place.tier = int(place.tier)
	place.seed = int(place.seed)
	hold.max_bulk = float(place.get("hold", HOLD))
	var d := w.data
	add_child(finds)
	finds.setup(self)
	add_child(happenings)
	happenings.setup(self)
	w.places.found["arrival"] = true
	var event := Conditions.event_of(place)
	w.creatures.boldness = (1.0 + 0.45 * (place.tier - 1)) * float(event.get("beasts", 1.0))
	game.loot.luck = 0.04 * (place.tier - 1) + float(event.get("luck", 0.0))
	game.loot.wealth = Loot.wealth_of(Regions.danger(place.kind, place.tier))
	game.loot.treasures = Regions.of(place.kind).rare
	w.world_map.show_region.call_deferred(Regions.radius(place.tier) * 1.5, place.name)   # The map is set up after this.
	var wagon := Hotspot.make(self, Vector3(2.8, 2.4, 4.6), Vector3(0, 1.2, 0), func() -> String: return "Wagon home", open_wagon)
	wagon.alt_prompt = func() -> String: return "Load the wagon   %d / %d l" % [ceili(hold.bulk()), hold.max_bulk]
	wagon.alt_action = func() -> void: game.ui.open_transfer(hold)
	var v := Vector2(ExpeditionCamp.WAGON.x, ExpeditionCamp.WAGON.y).rotated(-d.settlement_rot)
	var x := d.settlement.x + v.x
	var z := d.settlement.z + v.y
	wagon.position = Vector3(x, d.height_at(x, z), z)
	wagon.rotation.y = d.settlement_rot + ExpeditionCamp.WAGON_YAW
	if event.has("weather"):
		w.env.held = _weather(event)
	w.creatures.creature_died.connect(func(c: Creature) -> void:
		if not c.def.damage <= 0.0:
			beaten[String(c.def.id)] = int(beaten.get(String(c.def.id), 0)) + 1)


## Rain falls as snow in the cold lands.
func _weather(event: Dictionary) -> StringName:
	if place.kind in ["frozen", "peaks"]:
		return {rain = &"snow", storm = &"snowstorm"}.get(event.weather, StringName(event.weather))
	return StringName(event.weather)


func open_wagon() -> void:
	var p := ReturnPanel.new()
	p.run = self
	game.ui._open(p, "Wagon home")


func spawn_point() -> Vector3:
	var d := world.data
	var v := Vector2(0.0, 3.4).rotated(-d.settlement_rot)
	var x := d.settlement.x + v.x
	var z := d.settlement.z + v.y
	return Vector3(x, d.height_at(x, z) + 0.1, z)


## Looking into the country, away from the camp.
func spawn_yaw() -> float:
	return world.data.settlement_rot


func welcome() -> void:
	if not Session.arriving:   # A loaded game goes on where it was saved.
		return
	_began = world.env.day * 24.0 + world.env.hour
	var event := Conditions.event_of(place)
	if event.has("weather"):
		world.env.set_weather(_weather(event), true)
	world.hud.announce(place.name, "%s, %s" % [Regions.of(place.kind).title, Regions.DEPTHS[place.tier - 1].to_lower()])
	# The driver points out the great place and what lies nearest.
	game.chart.hear("heart")
	var near: Array = world.data.pois.filter(func(p: Dictionary) -> bool: return not p.type in ["arrival", "lode"] and not p.type in WildPlaces.SECRET and p.id != "heart")
	var camp := Vector2(world.data.settlement.x, world.data.settlement.z)
	near.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return Vector2(a.x, a.z).distance_squared_to(camp) < Vector2(b.x, b.z).distance_squared_to(camp))
	for p: Dictionary in near.slice(0, 2):
		game.chart.hear(p.id)
	var heart := game.chart.place("heart")
	if not heart.is_empty():
		var to := Vector2(heart.x, heart.z)
		get_tree().create_timer(5.5, false).timeout.connect(func() -> void: world.hud.toast("\"%s lies to the %s. I wait here with the wagon.\"" % [heart.name, PlaceInfo.bearing(camp, to)]))

	for i in int(place.get("guided", 0)):
		if finds.reveal(camp) == "":
			break
	if int(place.get("guided", 0)) > 0:
		get_tree().create_timer(9.5, false).timeout.connect(func() -> void: world.hud.toast("What the road does not show is marked on your map."))
	if "tracker" in place.get("provisions", []):
		get_tree().create_timer(13.5, false).timeout.connect(func() -> void: world.hud.toast(track()))


## What a paid tracker has read in the ground.
func track() -> String:
	var camp := Vector2(world.data.settlement.x, world.data.settlement.z)
	var out := PackedStringArray()
	for p: Dictionary in world.creatures.giants.plans:
		var at := Vector2(p.route[0][0], p.route[0][2])
		out.append("%s keeps to the %s, %s from here." % [Species.of(StringName(p.id)).title, PlaceInfo.bearing(camp, at), PlaceInfo.distance_text(at.distance_to(camp))])
	if world.ocean and world.ocean.legend != "":
		out.append("The fishermen do not go out any more. Something is in the deep water.")
	return "The tracker: \"%s\"" % (" ".join(out) if not out.is_empty() else "Nothing huge walks here. Deer, wolves, the usual.")


func to_dict() -> Dictionary:
	return {beaten = beaten, hold = hold.to_dict(), began = _began, finds = finds.to_dict(), happenings = happenings.to_dict(), generator = ExpeditionGenerator.VERSION}


func from_dict(d: Dictionary) -> void:
	hold.from_dict(d.get("hold", {}))
	hold.max_bulk = float(place.get("hold", HOLD))
	beaten = d.get("beaten", {})
	if int(d.get("generator", ExpeditionGenerator.VERSION)) != ExpeditionGenerator.VERSION:
		Session.arriving = true   # The land was reshaped since: start from the camp again.
	else:
		finds.from_dict(d.get("finds", {}))
		happenings.from_dict(d.get("happenings", {}))
	_began = d.get("began", world.env.day * 24.0 + world.env.hour)


# ---------------------------------------------------------------- the edge of the map

func _physics_process(delta: float) -> void:
	if world == null or not world.ready_to_play or _leaving:
		return
	_timer -= delta
	if _timer > 0.0:
		return
	_timer = 0.4
	var p := world.player.global_position
	var past := edge(p)
	if past < 0.0:
		_warned = false
		if world.player.is_on_floor():
			_good = p
	elif past > 45.0 and _good != Vector3.INF:
		world.player.teleport(_good + Vector3(0, 0.2, 0), world.player.facing())
		world.rig.snap()
		world.hud.toast("There is no way on. You turn back.")
	elif not _warned:
		_warned = true
		world.hud.toast("Beyond this point nobody would find you.")


## Metres past the end of the walkable country. Negative inside.
func edge(p: Vector3) -> float:
	var out := Vector2(p.x, p.z).length() - Regions.radius(place.tier) * 1.55
	return maxf(world.data.rim_at(p.x, p.z) - 35.0, out)
