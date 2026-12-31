class_name Tonics
extends Node
## What potions, and poison, do to the player. Each effect is a number of seconds left.

const EFFECTS := {
	&"stamina_potion": [&"vigour", 70.0], &"stoneskin_draught": [&"stoneskin", 120.0], &"ember_draught": [&"ember", 75.0], &"night_drops": [&"night_eyes", 200.0], &"antidote": [&"warded", 120.0], &"moon_elixir": [&"moon", 90.0], &"spirit": [&"dizzy", 25.0], &"gill_draught": [&"gills", 170.0],
	&"veil_draught": [&"veil", 150.0], &"amber_tonic": [&"amber", 240.0], &"starlight": [&"starlight", 180.0],
}
const NAMES := {vigour = "Vigour", stoneskin = "Stoneskin", ember = "Inner ember", night_eyes = "Night eyes", warded = "Warded against venom", moon = "Moonblessed", veil = "Unseen by beasts", amber = "Old summer", starlight = "Starlit", dizzy = "Light-headed", venom = "Venom", gills = "Breathing water"}

var game: Gameplay
var active: Dictionary[StringName, float] = {}
var _light := OmniLight3D.new()
var _bite := 0.0                   ## Damage per second of the venom.


func setup(g: Gameplay) -> void:
	game = g
	_light.light_color = Color(0.62, 0.74, 0.95)
	_light.omni_range = 26.0
	_light.omni_attenuation = 0.7
	_light.light_specular = 0.0
	_light.shadow_enabled = false
	_light.light_energy = 0.0
	_light.position.y = 2.6
	g.world.player.add_child(_light)


func has(id: StringName) -> bool:
	return active.get(id, 0.0) > 0.0


## Drinks or applies a mixture. False when it does nothing for the drinker.
func drink(s: ItemStack) -> bool:
	var p := game.world.player
	var q := 0.7 + s.quality * 0.7
	match s.id:
		&"healing_potion":
			p.health = minf(p.health + 75.0 * q, 100.0)
		&"moon_elixir":
			p.health = 100.0
			p.stamina = 100.0
			active.erase(&"venom")
		&"stamina_potion":
			p.stamina = 100.0
		&"antidote":
			active.erase(&"venom")
		&"fever_draught":
			p.health = minf(p.health + 40.0 * q, 100.0)
			active.erase(&"venom")
	if not EFFECTS.has(s.id):
		return s.id in [&"healing_potion", &"fever_draught"]
	active[EFFECTS[s.id][0]] = EFFECTS[s.id][1] * q
	return true


static func does(id: StringName) -> String:
	return {&"healing_potion": "Closes wounds at once.", &"stamina_potion": "Fills stamina and keeps it coming back faster.", &"antidote": "Ends poisoning and guards against venom for two minutes.", &"stoneskin_draught": "Halves the damage of blows for two minutes.",
		&"ember_draught": "Heals slowly and keeps the cold away.", &"night_drops": "Lets the eyes see in the dark for a few minutes.", &"moon_elixir": "Heals everything and keeps healing.", &"fever_draught": "Heals and breaks a poisoning.", &"gill_draught": "Lets you breathe under water for about three minutes.", &"spirit": "Burns. A base for stronger mixtures.",
		&"veil_draught": "Beasts notice you only when you almost touch them.", &"amber_tonic": "Four minutes without getting tired.", &"starlight": "Heals, halves every blow and lights the ground around you."}.get(id, "")


func poison(strength: float) -> void:
	if has(&"warded") or strength <= 0.0:
		return
	if not has(&"venom"):
		game.world.hud.toast("Venom burns in the wound. An antidote or fever draught would end it.")
	active[&"venom"] = 24.0
	_bite = strength


func _process(delta: float) -> void:
	if game == null or not game.world.ready_to_play:
		return
	var p := game.world.player
	for k: StringName in active.keys():
		active[k] -= delta
		if active[k] <= 0.0:
			active.erase(k)
	p.resist = (0.5 if has(&"stoneskin") or has(&"starlight") else 1.0) * (0.75 if Gear.carried(game, &"ironwood_shield") else 1.0)
	if p.health > 0.0:
		if has(&"vigour"):
			p.stamina = minf(p.stamina + delta * 14.0, 100.0)
		if has(&"amber"):
			p.stamina = minf(p.stamina + delta * 22.0, 100.0)
		if has(&"starlight"):
			p.health = minf(p.health + delta * 2.2, 100.0)
		if has(&"ember"):
			p.health = minf(p.health + delta * 1.6, 100.0)
		if has(&"moon"):
			p.health = minf(p.health + delta * 3.0, 100.0)
		if has(&"venom"):
			p.hurt(_bite * delta, "The venom reached your heart", false)
	_light.light_energy = move_toward(_light.light_energy, 1.6 if has(&"starlight") else (0.55 if has(&"night_eyes") and game.is_night() else 0.0), delta)


func lines() -> PackedStringArray:
	var out := PackedStringArray()
	for k in active:
		out.append("%s  %d:%02d" % [NAMES[String(k)], int(active[k]) / 60, int(active[k]) % 60])
	return out


func to_dict() -> Dictionary:
	return {active = active.duplicate(), bite = _bite}


func from_dict(d: Dictionary) -> void:
	for k: String in d.get("active", {}):
		if NAMES.has(k):
			active[StringName(k)] = d.active[k]
	_bite = d.get("bite", 0.0)
