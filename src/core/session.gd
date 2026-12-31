extends Node
## Autoload. Carries the choice made in the menu (slot, seed, save data) into the world scene, and the player between
## the permanent home and an expedition. A save has shared fields plus three parts: carried (what goes with the player),
## home (the property) and expedition (only while away).

const MENU := "res://scenes/main_menu.tscn"
const WORLD := "res://scenes/world.tscn"

var slot := 0
var world_seed := 1
var save_data := {}
var place := {}                    ## Empty at home, otherwise the expedition: {kind, seed, tier, hours, name}.
var arriving := false              ## The player just came through a transition, so the saved position does not count.
var report := {}                   ## What the last expedition brought. Home reads it once on arrival.


func start_new(new_slot: int, new_seed: int) -> void:
	slot = new_slot
	world_seed = new_seed
	save_data = {}
	place = {}
	arriving = false
	report = {}
	get_tree().change_scene_to_file(WORLD)


func load_slot(from: int) -> void:
	if load_data(from):
		get_tree().change_scene_to_file(WORLD)


func load_data(from: int) -> bool:
	save_data = SaveManager.read(from)
	if save_data.is_empty():
		return false
	if not save_data.has("carried"):
		save_data = _from_village(save_data)
	slot = from
	world_seed = int(save_data.seed)
	place = save_data.get("place", {})
	arriving = save_data.get("moved", false)
	report = {}
	return true


# ---------------------------------------------------------------- between home and expedition

## Everything at home is written down as it is, then the expedition scene opens.
func leave_home(to: Dictionary) -> void:
	_travel(to, {})


## Back to the property. `what` tells home how it went: {fell, found, hours, ...}.
func return_home(what := {}) -> void:
	_travel({}, what)


func _travel(to: Dictionary, what: Dictionary) -> void:
	var w := get_tree().current_scene as World
	if w:
		if not to.is_empty():
			w.gameplay.count("expeditions")
		save_data = JSON.parse_string(JSON.stringify(w.snapshot()))   # The same types as after loading a file.
	save_data.erase("expedition")
	save_data.place = to
	place = to
	arriving = true
	report = what
	get_tree().paused = false
	get_tree().change_scene_to_file(WORLD)


## Saves up to 0.4.0 were played in a village that no longer exists. The player keeps the business on paper, the goods and
## the money spent on leases, and starts on the new land.
func _from_village(old: Dictionary) -> Dictionary:
	var g: Dictionary = old.get("gameplay", {})
	var carried := {vitals = old.get("player", {})}
	for k: String in ["pack", "book", "known", "cooked", "best", "alchemy", "tonics", "tally", "beasts", "seen_beasts", "hands"]:
		if g.has(k):
			carried[k] = g[k]
	if carried.has("book"):
		carried.book.tier = 1   # They had the larger house already.
	var works: Dictionary = g.get("production", {}).get("works", {})
	for k: String in works:
		if works[k].get("owned", false) and carried.has("book"):
			carried.book.money = int(carried.book.get("money", 0)) + (170 if k != "kitchen" else 0) * int(works[k].get("level", 1))
	var shop: Dictionary = g.get("shop", {})
	var goods: Array = []
	for f: Dictionary in shop.get("fixtures", {}).values():
		for s: Variant in f.values():
			if s is Dictionary and s.has("id"):
				goods.append(s)
	var home := {shop = {storage = shop.get("storage", {}), pantry = shop.get("pantry", {}), cold = shop.get("cold", {}), delivery = shop.get("delivery", {}), held = goods}}
	return {seed = old.seed, version = old.get("version", 1), playtime = old.get("playtime", 0.0), day = old.get("day", 1), hour = old.get("hour", 8.0), weather = old.get("weather", "clear"), place = {}, carried = carried, home = home, moved = true}


func to_menu() -> void:
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().change_scene_to_file(MENU)


## The autoloads leave last, when the game closes.
func _exit_tree() -> void:
	Caches.release()


# ---------------------------------------------------------------- self test of exported builds

## `Hollowmere.exe -- --smoke-test` builds a world, plays a moment, saves, loads and writes user://smoke_test.log.
func _ready() -> void:
	if OS.get_cmdline_user_args().has("--smoke-test"):
		_smoke_test.call_deferred()


func _smoke_test() -> void:
	var log_file := FileAccess.open("user://smoke_test.log", FileAccess.WRITE)
	var note := func(text: String) -> void:
		print(text)
		log_file.store_line(text)
		log_file.flush()
	const SLOT := 97
	note.call("%s %s on %s, %s" % [ProjectSettings.get_setting("application/config/name"), ProjectSettings.get_setting("application/config/version"), OS.get_name(), RenderingServer.get_video_adapter_name()])
	await get_tree().process_frame
	start_new(SLOT, 1)
	var world: World = null
	while world == null or not world.ready_to_play:
		await get_tree().process_frame
		world = get_tree().current_scene as World
	note.call("world ready after %d ms, %d terrain patches, %d chunks" % [Time.get_ticks_msec(), world.terrain.loaded_count(), world.vegetation.loaded_count()])
	# Goods, shop and kitchen have to work in the exported file too.
	var g := world.gameplay
	g.shop.fixtures[0].put(0, ItemStack.make(&"bread", 5, 0.6))
	g.shop.set_open(true)
	for i in 30:
		g.shop.customers.quick_visit()
	var pot: KitchenVessel = g.shop.kitchen.vessels.pot
	for id: StringName in [&"venison", &"venison", &"carrot", &"carrot", &"water"]:
		pot.add(ItemStack.make(id, 1, 0.6))
	while pot.t < 1.1:
		pot.advance(0.2, 1.0)
		pot.stir(0.3)
	var dish: Dictionary = g.shop.kitchen.serve("pot")
	var trade: bool = g.book.today().sold > 0 and dish.stack != null and dish.stack.id == &"meat_stew" and Items.icon(&"bread") != null
	note.call("shop sold %d pieces for %d coins, cooked %s" % [g.book.today().sold, g.book.today().income, dish.stack.title() if dish.stack else "nothing"])
	g.ui.open_chronicle("Places")
	await get_tree().process_frame
	g.ui.open_board("Contracts")
	await get_tree().process_frame
	g.ui.close()
	world.toggle_map()
	await get_tree().process_frame
	world.toggle_map()
	# Mark out a sawmill, raise it, and look whether it can be used.
	g.book.money = 900
	for id: StringName in Property.catalogue().sawmill.goods:
		for i in 9:
			g.property.yard.add(ItemStack.make(id, 10, 0.5))
	g.ui.open_build()
	await get_tree().process_frame
	g.ui.close()
	var site := g.property.place("sawmill", Vector2(17, -1.5), -0.4)
	if site:
		site.hammer(99.0)
	var wider: bool = g.contracts.offers.size() > 0 and site != null and site.is_finished() and g.production.works.sawmill.owned and site.find_children("*", "MeshInstance3D", true, false).size() > 1
	note.call("%d buildings raised, %d contracts on the board" % [g.property.built_count(), g.contracts.offers.size()])
	# Move a shelf in the planning view and build on a room.
	g.ui.open_furnish()
	await get_tree().process_frame
	var plan := g.ui.station as FurnishView
	plan.take_up(g.shop.furnishing.find("shelf_a"))
	plan.at = Vector2(-2.16, 2.68)
	var arranged := plan.set_down()
	g.ui.close()
	g.shop.furnishing.add_room("north")
	g.shop.refurnish()
	arranged = arranged and g.shop.fixtures.size() == 2 and g.shop.layout.reaches(Vector3(0, ShopLayout.F, -4.0))
	note.call("shelf moved and back room open: %s" % arranged)
	# What 0.7 added: own stores, dishes without a food group, building levels, land conditions, the way home.
	g.shop.storage.add(ItemStack.make(&"plank", 10, 0.5))
	g.book.money = 900
	var chest := false
	for i in 200:
		if not chest:
			chest = g.shop.furnishing.add("chest_small", Vector2(-2.6 + (i % 20) * 0.25, -2.6 + (i / 20) * 0.5), i % 4, 0) == ""
	g.shop.refurnish()
	for id: String in Structure.NEEDS[2]:
		g.property.yard.add(ItemStack.make(StringName(id), 20, 0.5))
	g.book.reputation = 60.0
	var shed := g.property.place("shed", Vector2(-17, 3), 0.0)
	if shed:
		shed.hammer(99.0)
	var better: bool = shed != null and shed.grow() and shed.level == 2
	var known := Species.of(&"rat") != null and Species.of(&"spider") != null and Items.icon(&"silk_shawl") != null and not Conditions.event_of({kind = "temperate", tier = 1, seed = 5}).is_empty()
	g.ui.open_prep()
	await get_tree().process_frame
	g.ui.open_ledger("Customers")
	await get_tree().process_frame
	g.ui.close()
	var newer: bool = chest and g.shop.stores.size() == 1 and better and known
	note.call("chest placed %s, shed improved %s, new creatures and goods %s" % [chest, better, known])
	# The giants of 0.8: models, clips, voices and the goods they leave.
	var tall: bool = Giants.all().kinds.size() == 6
	for id: String in Giants.all().kinds:
		var def := Species.of(StringName(id))
		var model := (load("res://assets/models/creatures/%s.glb" % id) as PackedScene).instantiate()
		tall = tall and model.find_child("Far*", true, false) != null and ResourceLoader.exists("res://assets/audio/beasts/%s_call.wav" % def.voice) and def.drops.keys().all(func(i: StringName) -> bool: return Items.icon(i) != null)
		model.free()
	newer = newer and tall and g.property != null and Arms.note(&"rime_blade") != ""
	note.call("giants and their goods in the build: %s" % tall)
	# The rest of phase 5: regions, sea, large buildings. Everything that is only named in data has to be in the build.
	var whole: bool = Regions.all().size() == 12 and Property.catalogue().has("high_lantern")
	for id: String in SeaLife.table():
		var def := Species.of(StringName(id))
		whole = whole and def != null and def.models.all(func(m: StringName) -> bool: return ResourceLoader.exists("res://assets/models/creatures/%s.glb" % m))
	for b: Dictionary in Property.catalogue().values():
		whole = whole and (String(b.get("model", "")) == "" or ResourceLoader.exists(Structure.path_of(b.model)))
	for id: StringName in Items.all():
		whole = whole and ResourceLoader.exists("res://assets/models/items/%s.glb" % id)
	newer = newer and whole
	note.call("regions, sea animals, buildings and goods in the build: %s" % whole)
	Input.action_press("move_forward")
	var from := world.player.global_position
	var t := Time.get_ticks_msec()
	var first_frame := Engine.get_process_frames()
	for i in 120:   # Two seconds of game time, however slowly the machine draws.
		await get_tree().physics_frame
	var fps := (Engine.get_process_frames() - first_frame) * 1000.0 / (Time.get_ticks_msec() - t)
	Input.action_release("move_forward")
	var walked := from.distance_to(world.player.global_position)
	note.call("walked %.1f m in 2 s of game time at %.1f fps" % [walked, fps])
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("user://smoke_test.png")
	world.save_game(false)
	var readable := int(SaveManager.read(SLOT).get("seed", -1)) == 1
	note.call("save readable: %s" % readable)
	SaveManager.erase(SLOT)
	var passed := readable and trade and wider and arranged and newer and walked > 4.0
	note.call("SMOKE TEST PASSED" if passed else "SMOKE TEST FAILED")
	get_tree().quit(0 if passed else 1)
