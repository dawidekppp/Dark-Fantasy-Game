extends Node
## godot --headless res://tests/compile_check.tscn    Loads every script and fails on the first that does not compile.
func _ready() -> void:
	var bad := 0
	for dir in ["core", "data", "items", "world", "player", "ui", "gameplay", "shop", "cooking", "alchemy", "production", "people", "creatures", "ocean", "home", "expedition", "exploration"]:
		for f in DirAccess.get_files_at("res://src/" + dir):
			if f.ends_with(".gd") and not (load("res://src/%s/%s" % [dir, f]) as GDScript).can_instantiate():
				print("FAILED ", f)
				bad += 1
	print("compile check: %d failures" % bad)
	get_tree().quit(bad)
