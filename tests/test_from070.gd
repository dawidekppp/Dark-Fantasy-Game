extends Node
## godot --headless --fixed-fps 60 res://tests/test_from070.tscn    Needs a save in slot 91 written by 0.7.0 with 777 coins and 3 venison.
func _ready() -> void:
	Session.load_data(91)
	var w := (load(Session.WORLD) as PackedScene).instantiate() as World
	add_child(w)
	while not w.ready_to_play:
		await get_tree().process_frame
	var n := 0
	for s: ItemStack in w.gameplay.pack.stacks:
		n += s.count if s.id == &"venison" else 0
	print("money %d of 777, venison %d of 3" % [w.gameplay.book.money, n])
	var ok := w.gameplay.book.money == 777 and n == 3
	print("RESULT %d failures" % (0 if ok else 1))
	get_tree().quit(0 if ok else 1)
