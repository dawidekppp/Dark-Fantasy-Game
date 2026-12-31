class_name Biomes
extends RefCounted
## Read-only access to all BiomeDef resources, indexed by WorldData.Biome. An expedition region may bring its own version of
## a biome: data/biomes/variants/<region>_<biome id>.tres takes the place of the common one while the player is there.

const DIR := "res://data/biomes"
static var _all: Array[BiomeDef] = []
static var _here: Array[BiomeDef] = []
static var _kind := ""


static func all() -> Array[BiomeDef]:
	if _here.is_empty():
		use(_kind)
	return _here


## Called before a land is generated. "" is home.
static func use(kind: String) -> void:
	if _all.is_empty():
		var found: Array[BiomeDef] = []
		for f in ResourceLoader.list_directory(DIR):
			if f.ends_with(".tres"):
				found.append(load(DIR.path_join(f)))
		found.sort_custom(func(a: BiomeDef, b: BiomeDef) -> bool: return a.id < b.id)
		_all = found
	_kind = kind
	var list := _all.duplicate()
	for i in list.size():
		var p := "%s/variants/%s_%d.tres" % [DIR, kind, i]
		if kind != "" and ResourceLoader.exists(p):
			list[i] = load(p)
	_here = list


static func of(id: int) -> BiomeDef:
	return all()[id]
