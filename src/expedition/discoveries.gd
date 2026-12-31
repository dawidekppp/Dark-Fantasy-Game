class_name Discoveries
extends Node3D
## What can be read and touched at the places of an expedition: written notes that tell what happened there and
## sometimes lead on to a hidden cache or a wonder, and the water of the moonwell. Child of ExpeditionRun.

const PATH := "res://data/expeditions/stories.json"
const RANGE := 110.0
## Where the note lies: local x, z and height above the ground. Elsewhere it lies beside the way in.
const SPOT := {
	barrow = Vector3(3.6, 13.6, 0.0), cavern = Vector3(2.6, 3.9, 0.05), old_fort = Vector3(3.0, 1.6, 0.0), lost_expedition = Vector3(2.7, -0.8, 0.8), broken_bridge = Vector3(-1.2, 6.6, 4.66), ziggurat = Vector3(1.4, 2.2, 0.05),
	cloister = Vector3(13.0, -6.8, 0.0), overgrown_shrine = Vector3(1.4, 2.6, 0.0), sunken_ruin = Vector3(1.6, -3.4, 0.0), castle = Vector3(1.8, 14.5, 0.0), temple = Vector3(1.6, 15.0, 0.0), mine = Vector3(3.2, 22.0, 0.0), lab_ruin = Vector3(1.8, 8.6, 0.0),
	great_tree = Vector3(2.0, 11.0, 0.0), ruin_tower = Vector3(2.4, 6.0, 0.0), ruin_house = Vector3(2.0, 6.0, 0.0), ruin_cabin = Vector3(2.0, 5.2, 0.0), lighthouse = Vector3(3.0, 6.6, 0.0), watchtower = Vector3(2.4, 5.4, 0.0), lost_village = Vector3(1.8, 1.9, 0.0), hidden_glen = Vector3(2.6, -0.6, 0.0),
	moonwell = Vector3(1.5, 4.9, 0.0), crater = Vector3(3.6, 7.0, 0.0),
}

static var _all: Dictionary = {}

var run: ExpeditionRun
var game: Gameplay
var read: Dictionary = {}            ## Place id -> true.
var drunk := false                   ## The moonwell helps once a visit.
var _live: Dictionary[String, Node3D] = {}
var _timer := 0.0


static func all() -> Dictionary:
	if _all.is_empty():
		_all = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	return _all


func setup(r: ExpeditionRun) -> void:
	run = r
	game = r.game


func _process(delta: float) -> void:
	_timer -= delta
	if _timer > 0.0 or game == null or not game.world.ready_to_play:
		return
	_timer = 0.7
	var f := game.world.player.global_position
	for p in game.world.data.pois:
		if not all().has(p.type):
			continue
		var d := Vector2(p.x - f.x, p.z - f.z).length()
		if d < RANGE and not _live.has(p.id):
			_live[p.id] = _build(p)
		elif d > RANGE + 40.0 and _live.has(p.id):
			_live[p.id].queue_free()
			_live.erase(p.id)


## Which text lies here. The same place in the same land always tells the same story.
func story_of(p: Dictionary) -> Dictionary:
	var list: Array = all()[p.type]
	return list[hash([game.world.data.world_seed, p.id, "story"]) % list.size()]


func _build(p: Dictionary) -> Node3D:
	var root := Node3D.new()
	add_child(root)
	var data := game.world.data
	var at: Vector3 = SPOT.get(p.type, Vector3(1.9, 2.6, 0.0))
	var v := Vector2(p.x, p.z) + Vector2(at.x, at.z).rotated(-float(p.rot))
	root.position = Vector3(v.x, data.height_at(v.x, v.y) + at.y, v.y)
	root.rotation.y = float(p.rot) + 0.4
	var paper := Items.model(&"recipe_page")
	paper.scale = Vector3.ONE * 1.5
	root.add_child(paper)
	var story := story_of(p)
	Hotspot.make(root, Vector3(0.8, 0.5, 0.8), Vector3(0, 0.2, 0), func() -> String: return "Read: %s" % story.title, func() -> void: open(p, story), paper)
	if p.type == "moonwell":
		var bowl := Hotspot.make(root, Vector3(5.6, 1.4, 5.6), Vector3.ZERO, func() -> String: return "Drink from the moonwell" if not drunk else "", drink)
		bowl.global_position = Vector3(p.x, data.height_at(p.x, p.z) + 0.2, p.z)
	return root


func drink() -> void:
	if drunk:
		return
	drunk = true
	var pl := game.world.player
	pl.health = 100.0
	pl.stamina = 100.0
	game.tonics.active.erase(&"venom")
	game.tonics.active[&"moon"] = 420.0
	game.sound(&"eat")
	game.world.ambience.chime()
	game.world.hud.announce("The moonwell", "Cold, silver, and suddenly nothing hurts")


func open(p: Dictionary, story: Dictionary) -> void:
	var gain := ""
	if not read.has(p.id):
		read[p.id] = true
		game.count("notes")
		if story.has("recipe") and not game.known.has(StringName(story.recipe)):
			game.learn(StringName(story.recipe))
			gain = "You have learned a recipe: %s." % Items.of(StringName(story.recipe)).title
		elif story.has("formula") and not game.alchemy.known.has(StringName(story.formula)):
			game.alchemy.learn(StringName(story.formula))
			gain = "You have learned a formula: %s." % Items.of(StringName(story.formula)).title
		elif story.has("clue"):
			gain = reveal(Vector2(p.x, p.z), story.clue == "wonder")
	var panel := NotePanel.new()
	panel.text = story.text
	panel.gain = gain
	game.ui._open(panel, story.title, p.get("name", ""))


## Puts the nearest secret on the map. Returns the sentence that says so, or nothing when none is left.
func reveal(from: Vector2, wonder := false) -> String:
	var p := nearest_secret(from, wonder)
	if p.is_empty():
		return ""
	game.chart.hear(p.id)
	return "%s, %s to the %s. It is on your map now." % ["Something lies hidden" if p.type == "cache" else p.name, PlaceInfo.distance_text(Vector2(p.x, p.z).distance_to(from)), PlaceInfo.bearing(from, Vector2(p.x, p.z))]


func nearest_secret(from: Vector2, wonder := false) -> Dictionary:
	var best := {}
	var near := INF
	for p in game.world.data.pois:
		if p.type in WildPlaces.SECRET and not game.chart.knows(p.id):
			var d := Vector2(p.x, p.z).distance_to(from) + (3000.0 if wonder == (p.type == "cache") else 0.0)   # The other sort only when nothing else is left.
			if d < near:
				near = d
				best = p
	return best


func to_dict() -> Dictionary:
	return {read = read.keys(), drunk = drunk}


func from_dict(d: Dictionary) -> void:
	for id: String in d.get("read", []):
		read[id] = true
	drunk = d.get("drunk", false)
