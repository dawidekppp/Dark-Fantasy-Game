class_name Species
extends RefCounted
## Read-only access to all SpeciesDef resources.

const DIR := "res://data/creatures"
static var _all: Dictionary[StringName, SpeciesDef] = {}


static func all() -> Dictionary[StringName, SpeciesDef]:
	if _all.is_empty():
		for f in ResourceLoader.list_directory(DIR):
			if f.ends_with(".tres"):
				var d: SpeciesDef = load(DIR.path_join(f))
				_all[d.id] = d
	return _all


static func of(id: StringName) -> SpeciesDef:
	return all()[id]
