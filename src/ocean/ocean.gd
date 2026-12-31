class_name Ocean
extends Node3D
## The living sea of an expedition land: growth, fish, animals, and at most one legend. Child of World.
## Everything rests while the player is far from the water.

const LEGEND_NAMES := {megalodon = "The Drowner", kraken = "The Kraken"}
## Chance in per cent of a legend, by depth of the expedition. Decided by the seed of the place, so trying again changes nothing.
const LEGEND_CHANCE := {coast = [0, 3, 6], deep = [4, 9, 14]}
const HUNT := 330.0                ## Radius of the legend's waters.
const NOTICE := 22.0               ## Seconds in them before it takes an interest.

var world: World
var game: Gameplay
var data: WorldData
var garden := SeaGarden.new()
var shoals := Shoals.new()
var life: SeaLife
var region := ""
var wet := false                   ## The sea is close to the player.
var legend := ""                   ## megalodon, kraken or nothing.
var lair := Vector3.INF
var fate := ""                     ## "" still out there, slain, beaten, spared, gone
var beast: SeaCreature
var _interest := 0.0
var _timer := 0.0
var _call := 20.0
var _omen := 0
var _escape := 0.0
var _told := {}
var _signs: Dictionary[String, Hotspot] = {}
var _voice := AudioStreamPlayer3D.new()


func setup(w: World) -> void:
	world = w
	game = w.gameplay
	data = w.data
	region = Session.place.kind
	add_child(garden)
	garden.setup(game)
	add_child(shoals)
	shoals.setup(game)
	life = SeaLife.new(self)
	_voice.bus = "Ambience"
	_voice.unit_size = 60.0
	_voice.max_distance = 1500.0
	add_child(_voice)
	legend = decide(Session.place)
	if legend != "":
		var at := SeaFloor.spots(data, "lair", 1, 44.0, 110.0, 200.0, 0.7)
		if at.is_empty():
			legend = ""
		else:
			lair = at[0]


## Which legend lives in the sea of a place, if any.
static func decide(place: Dictionary) -> String:
	if place.has("legend"):
		return place.legend
	var list: Array = LEGEND_CHANCE.get(place.kind, [0, 0, 0])
	var roll := absi(hash([int(place.seed), "legend of the sea"]))
	if roll % 1000 >= int(list[int(place.tier) - 1]) * 10:
		return ""
	return "megalodon" if (roll / 1000) % 2 == 0 else "kraken"


func _process(delta: float) -> void:
	if world == null or data.sea_dir == Vector2.ZERO:
		return
	var p := world.player.global_position
	_timer -= delta
	if _timer <= 0.0:
		_timer = 0.4
		wet = _near_sea(p)
		life.refresh(p, is_instance_valid(beast))
		_read_signs(p)
		if not wet:
			shoals.clear()
	if not wet:
		garden.clear()
		return
	garden.follow(p)
	shoals.hush = is_instance_valid(beast) or _omen > 0
	shoals.advance(delta, p)
	if world.ready_to_play:
		_legend(delta, p)


func _near_sea(p: Vector3) -> bool:
	if SeaFloor.depth_at(data, p.x, p.z) > 0.5:
		return true
	for i in 8:
		var q := Vector2.from_angle(i * TAU / 8.0) * 60.0
		if SeaFloor.depth_at(data, p.x + q.x, p.z + q.y) > 1.0:
			return true
	return false


# ---------------------------------------------------------------- the legend

func _legend(delta: float, p: Vector3) -> void:
	if legend == "" or fate != "":
		return
	var away := Vector2(p.x - lair.x, p.z - lair.z).length()
	_call -= delta
	if _call <= 0.0 and away < 1100.0 and not is_instance_valid(beast):   # Heard long before it is seen.
		_call = randf_range(45.0, 85.0)
		_voice.global_position = Vector3(lair.x, -10.0, lair.z)
		_voice.stream = load("res://assets/audio/beasts/%s_call.wav" % legend)
		_voice.volume_db = lerpf(4.0, -10.0, clampf(away / 1100.0, 0.0, 1.0))
		_voice.pitch_scale = randf_range(0.92, 1.0)
		_voice.play()
	if is_instance_valid(beast):
		return
	var at_sea := world.player.seat is Boat or world.player.mode == Player.Mode.SWIM
	if away > HUNT or not at_sea or SeaFloor.depth_at(data, p.x, p.z) < (30.0 if legend == "kraken" else 20.0):
		_interest = maxf(_interest - delta * 0.5, 0.0)
		if _interest <= 0.0:
			_omen = 0
		return
	_interest += delta
	if _omen == 0 and _interest > NOTICE * 0.4:
		_omen = 1
		world.env.set_weather(&"mist" if legend == "megalodon" else &"cloudy")   # The sky knows it first.
		world.hud.toast("The water has gone quiet. Not a fish anywhere.")
	elif _omen == 1 and _interest > NOTICE * 0.75:
		_omen = 2
		_voice.global_position = p + Vector3(20, -30, 10)
		_voice.stream = load("res://assets/audio/beasts/%s_call.wav" % legend)
		_voice.volume_db = 5.0
		_voice.play()
		world.creatures.heavy_step.emit(p, 1.2)
		world.hud.toast("Something below answers the oars." if world.player.seat else "You feel it in your chest before you hear it.")
	elif _interest > NOTICE:
		call_up(p)


## Brings the legend up near a point.
func call_up(p: Vector3) -> SeaCreature:
	shoals.clear()
	life.refresh(p, true)
	var def := Species.of(StringName(legend))
	var at := Vector3(p.x, -44.0, p.z)
	if legend == "megalodon":
		at = p + Vector3(data.sea_dir.x, 0, data.sea_dir.y) * 125.0
		at.y = maxf(-26.0, data.height_at(at.x, at.z) + 4.0)
	else:
		at.y = maxf(at.y, data.height_at(p.x, p.z) + 4.0)
	beast = life.spawn(def, at, 1, "sea:legend").members[0]
	beast.set("ocean", self)
	if beast is Kraken:
		(beast as Kraken).rouse(self)
	return beast


## Lines that go with what happens. Each is said once per encounter.
func told(what: String) -> void:
	if _told.has(what):
		return
	_told[what] = true
	match what:
		"fin":
			world.env.set_weather(&"cloudy")
			world.hud.announce("The Drowner", "Older than the harbours. The shallows are your friend")
		"bump":
			world.hud.toast("It has felt how heavy you are. Row for the shallows, or turn hard when it charges.")
		"arms":
			world.hud.announce("The Kraken", "The sea stands up around you")
			get_tree().create_timer(4.0, false).timeout.connect(func() -> void: world.hud.toast("Hold still. It is looking at you."))
		"angry":
			world.env.set_weather(&"storm")
			world.hud.toast("Watch which arm leans back. An arm that has struck lies still for a moment.")


func note_escape(dt: float) -> void:
	_escape += dt


func _close(how: String) -> void:
	fate = how
	world.env.set_weather(&"cloudy")
	_told.clear()
	_omen = 0
	game.count("legends")
	game.count("legend_" + legend)


func legend_spared(_c: SeaCreature) -> void:
	_close("spared")
	world.hud.announce("It lets you go", "Not one in a hundred can say that")
	var p := world.player.global_position
	game.drop_stack(ItemStack.make(&"black_pearl", 1, 0.95), Vector3(p.x + 1.2, 0.05, p.z), true)


func legend_beaten(c: SeaCreature) -> void:
	if fate != "":
		return
	_close("beaten")
	var p := world.player.global_position
	if legend == "megalodon":
		world.hud.announce("The Drowner turns away", "It leaves a tooth in the wood")
		_hand(&"megalodon_tooth", 1, p)
	else:
		world.hud.announce("The arms let go", "The water stays black for a long time")
		_hand(&"kraken_ink", 2, p)
		_hand(&"kraken_beak", 1 if randf() < 0.35 else 0, p)
	c.eco.creature_hit.emit(c)


func legend_slain(_c: SeaCreature) -> void:
	if fate == "":
		_close("slain")
	fate = "slain"
	world.hud.announce("%s is dead" % LEGEND_NAMES[legend], "Nobody will believe you without proof")


func legend_left(c: SeaCreature) -> void:
	if fate == "":   # It lost sight of them. It will still be there tomorrow.
		_interest = -90.0
		_omen = 0
		_told.clear()
		world.hud.toast("The sea lies flat again, as if nothing had been there.")
	beast = null
	c.queue_free()


func _hand(id: StringName, n: int, p: Vector3) -> void:
	if n <= 0:
		return
	var s := ItemStack.make(id, n, 0.9)
	game.collect(s)
	if s.count > 0:
		game.drop_stack(s, Vector3(p.x + 1.0, maxf(p.y, 0.05), p.z), true)


# ---------------------------------------------------------------- signs of it

## A log in the first wreck and marks on the hulls tell what lives here, before it shows itself.
func _read_signs(p: Vector3) -> void:
	for q in data.pois:
		if not q.type in ["sunken_ship", "whale_fall"]:
			continue
		var near := Vector2(q.x - p.x, q.z - p.z).length() < 120.0
		if near and not _signs.has(q.id):
			var side := Vector2(4.8, 3.0).rotated(-q.rot)
			var h := Hotspot.make(self, Vector3(1.4, 1.4, 1.4), Vector3(0, 0.7, 0), func() -> String: return "Read the scratched plank" if q.type == "sunken_ship" else "Look at the bite marks", _tell.bind(q))
			h.position = Vector3(q.x + side.x, data.height_at(q.x + side.x, q.z + side.y), q.z + side.y)
			ModelSpawner.spawn(h, &"anchor" if q.type == "sunken_ship" else &"bones_a", Transform3D(Basis(Vector3.RIGHT, 1.1), Vector3(0, 0.15, 0)), 60.0)
			_signs[q.id] = h
		elif not near and _signs.has(q.id):
			_signs[q.id].queue_free()
			_signs.erase(q.id)


func _tell(q: Dictionary) -> void:
	game.count("sea_signs")
	var way := PlaceInfo.bearing(Vector2(q.x, q.z), Vector2(lair.x, lair.z)) if legend != "" else ""
	var text := "\"Struck the reef in clear weather. No one to blame but me.\""
	if q.type == "whale_fall":
		text = "Small teeth did this, and time. Sharks, crabs, the usual heirs."
		if legend == "megalodon":
			text = "One bite, wide as a cart. The ribs were cut, not broken. Whatever it was went %s." % way
		elif legend == "kraken":
			text = "Round scars on every rib, as big as plates. They lead %s." % way
	elif legend == "megalodon":
		text = "\"It follows the hull at night and never blows. We ran from the deep water in the %s. Not far enough.\"" % way
	elif legend == "kraken":
		text = "\"Sea black as ink to the %s. Do not row. Do not cut. Sit still and it may tire of you.\"" % way
	world.hud.toast(text)


# ---------------------------------------------------------------- saving

func to_dict() -> Dictionary:
	return {fate = fate, lost = life.lost, legend = legend}


func from_dict(d: Dictionary) -> void:
	fate = d.get("fate", "")
	for k: String in d.get("lost", {}):
		life.lost[k] = int(d.lost[k])
