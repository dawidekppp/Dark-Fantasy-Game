class_name SaveManager
extends RefCounted
## Reads and writes save slots. A save holds the seed plus everything the player changed, never generated data.
## Writes go to a temporary file first and the previous save is kept as a backup.

const DIR := "user://saves"
const SLOTS := 8
const VERSION := 1


static func path(slot: int) -> String:
	return "%s/slot_%d.json" % [DIR, slot]


static func write(slot: int, data: Dictionary) -> Error:
	DirAccess.make_dir_recursive_absolute(DIR)
	data.version = VERSION
	data.saved_at = Time.get_datetime_string_from_system(false, true)
	var tmp := path(slot) + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	f.store_string(JSON.stringify(data))
	f.close()
	if f.get_error() != OK and f.get_error() != ERR_FILE_EOF:
		return f.get_error()
	var dir := DirAccess.open(DIR)
	if FileAccess.file_exists(path(slot)):
		dir.rename(path(slot), path(slot) + ".bak")
	return dir.rename(tmp, path(slot))


static func picture_path(slot: int) -> String:
	return "%s/slot_%d.jpg" % [DIR, slot]


static func write_picture(slot: int, img: Image) -> void:
	img.save_jpg(picture_path(slot), 0.8)


static func picture(slot: int) -> Image:
	return Image.load_from_file(picture_path(slot)) if FileAccess.file_exists(picture_path(slot)) else null


## Empty dictionary when the slot is free or unreadable; falls back to the backup copy.
static func read(slot: int) -> Dictionary:
	for p: String in [path(slot), path(slot) + ".bak"]:
		if FileAccess.file_exists(p):
			var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(p))
			if d is Dictionary and d.has("seed") and int(d.get("version", 0)) <= VERSION:
				return d
	return {}


static func erase(slot: int) -> void:
	for p: String in [path(slot), path(slot) + ".bak", picture_path(slot)]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)


static func newest_slot() -> int:
	var best := -1
	var stamp := ""
	for s in SLOTS:
		var d := read(s)
		if not d.is_empty() and str(d.get("saved_at", "")) >= stamp:
			stamp = str(d.get("saved_at", ""))
			best = s
	return best


static func free_slot() -> int:
	for s in SLOTS:
		if read(s).is_empty():
			return s
	return -1
