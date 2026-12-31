class_name DataFiles
extends RefCounted
## Reads a JSON table together with its additions: `items.json` plus every `items.<something>.json` beside it.
## New content can so be kept in files of its own.


static func read(path: String) -> Dictionary:
	var out: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	var dir := path.get_base_dir()
	var stem := path.get_file().trim_suffix(".json") + "."
	var more := Array(DirAccess.get_files_at(dir))
	more.sort()
	for f: String in more:
		if f.begins_with(stem) and f.ends_with(".json") and f != path.get_file():
			out.merge(JSON.parse_string(FileAccess.get_file_as_string(dir.path_join(f))), true)
	return out
