class_name Biomes
extends RefCounted
## Read-only access to all BiomeDef resources, indexed by WorldData.Biome.

const DIR := "res://data/biomes"
static var _all: Array[BiomeDef] = []


static func all() -> Array[BiomeDef]:
	if _all.is_empty():
		var found: Array[BiomeDef] = []
		for f in ResourceLoader.list_directory(DIR):
			if f.ends_with(".tres"):
				found.append(load(DIR.path_join(f)))
		found.sort_custom(func(a: BiomeDef, b: BiomeDef) -> bool: return a.id < b.id)
		_all = found
	return _all


static func of(id: int) -> BiomeDef:
	return all()[id]
