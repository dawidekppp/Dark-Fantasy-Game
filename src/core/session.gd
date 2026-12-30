extends Node
## Autoload. Carries the choice made in the menu (slot, seed, save data) into the world scene.

const MENU := "res://scenes/main_menu.tscn"
const WORLD := "res://scenes/world.tscn"

var slot := 0
var world_seed := 1
var save_data := {}


func start_new(new_slot: int, new_seed: int) -> void:
	slot = new_slot
	world_seed = new_seed
	save_data = {}
	get_tree().change_scene_to_file(WORLD)


func load_slot(from: int) -> void:
	if load_data(from):
		get_tree().change_scene_to_file(WORLD)


func load_data(from: int) -> bool:
	save_data = SaveManager.read(from)
	if save_data.is_empty():
		return false
	slot = from
	world_seed = int(save_data.seed)
	return true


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
	g.projects.finish("market")
	g.ui.open_chronicle("Places")
	await get_tree().process_frame
	g.ui.open_board("Village")
	await get_tree().process_frame
	g.ui.close()
	world.toggle_map()
	await get_tree().process_frame
	world.toggle_map()
	var boat := g.boats.fetch(g.boats.ids()[0])
	var wider := g.contracts.offers.size() > 0 and g.outposts.all.size() > 1 and boat.find_children("*", "MeshInstance3D", true, false).size() > 1 and g.projects.has("market")
	note.call("%d boats, %d places to trade, %d contracts on the board" % [g.boats.ids().size(), g.outposts.all.size(), g.contracts.offers.size()])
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
	var passed := readable and trade and wider and walked > 4.0
	note.call("SMOKE TEST PASSED" if passed else "SMOKE TEST FAILED")
	get_tree().quit(0 if passed else 1)
