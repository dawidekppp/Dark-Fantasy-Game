extends Node
## Screenshots of the menu screens: godot --resolution 1280x720 res://tests/capture_menu.tscn -- --windowed out=/tmp/shots

func _ready() -> void:
	var out := "/tmp/shots"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out = a.trim_prefix("out=")
	var menu := (load("res://scenes/main_menu.tscn") as PackedScene).instantiate()
	add_child(menu)
	await _save(out + "/menu_main.png")
	menu._show_new()
	await _save(out + "/menu_new.png")
	menu._show_settings()
	await _save(out + "/menu_settings.png")
	menu._show_load()
	await _save(out + "/menu_load.png")
	get_tree().quit()


func _save(path: String) -> void:
	for i in 4:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
