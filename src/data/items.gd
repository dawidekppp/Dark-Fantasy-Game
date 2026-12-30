class_name Items
extends RefCounted
## Item database. Edit data/items/items.json to add or balance items.

const FILE := "res://data/items/items.json"
static var _all: Dictionary[StringName, ItemDef] = {}


static var _icons: Dictionary[StringName, Texture2D] = {}


static func all() -> Dictionary[StringName, ItemDef]:
	if _all.is_empty():
		var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(FILE))
		for k: String in d:
			_all[StringName(k)] = ItemDef.from_dict(k, d[k])
	return _all


static func has(id: StringName) -> bool:
	return all().has(id)


static func of(id: StringName) -> ItemDef:
	return all()[id]


static func icon(id: StringName) -> Texture2D:
	var p := "res://assets/icons/%s.png" % id
	if not _icons.has(id):   # Kept, because drawing by hand does not hold on to a texture.
		_icons[id] = load(p) if ResourceLoader.exists(p) else null
	return _icons[id]


## Model of one piece with game materials, or a small sack when no model exists.
static func model(id: StringName) -> Node3D:
	var p := "res://assets/models/items/%s.glb" % id
	if not ResourceLoader.exists(p):
		p = "res://assets/models/items/sack.glb"
	var n: Node3D = (load(p) as PackedScene).instantiate()
	MaterialLibrary.apply(n)
	return n
