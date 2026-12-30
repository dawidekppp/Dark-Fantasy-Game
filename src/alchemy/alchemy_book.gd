class_name AlchemyBook
extends RefCounted
## What the player has learned about alchemy, and the flask and mortar as they were left.

var game: Gameplay
var known: Dictionary[StringName, bool] = {}
var lore: Dictionary[StringName, bool] = {}    ## Reagents whose essence is understood: ground at least once.
var brewed: Dictionary[StringName, int] = {}
var best: Dictionary[StringName, float] = {}
var flask := Flask.new()


func setup(g: Gameplay) -> void:
	game = g
	for p in Alchemy.potions().values():
		if p.known:
			learn(p.id, true)
	flask.turned.connect(_on_turned)


func _on_turned() -> void:
	if game.world and game.world.ready_to_play and game.world.player.global_position.distance_to(game.sites.point("apothecary", Vector3.ZERO)) < 30.0:
		game.sound(&"bell")
		game.world.hud.toast("The flask has turned clear.")


func learn(id: StringName, quiet := false) -> void:
	if known.has(id):
		return
	known[id] = true
	for r: StringName in Alchemy.potions()[id].usual:   # Knowing a mixture means knowing its parts.
		lore[r] = true
	if not quiet:
		game.sound(&"page")
		game.world.hud.announce(Items.of(id).title, "A new mixture for the journal")


## Returns true when this was new.
func study(id: StringName) -> bool:
	if lore.has(id) or not Alchemy.reagents().has(id):
		return false
	lore[id] = true
	return true


func note_brewed(id: StringName, n: int, quality: float) -> void:
	brewed[id] = brewed.get(id, 0) + n
	best[id] = maxf(best.get(id, 0.0), quality)


## Reads a page of formulas. False when there is nothing left to learn.
func read_page(rng: RandomNumberGenerator) -> bool:
	var unknown := Alchemy.potions().values().filter(func(p: PotionDef) -> bool: return not known.has(p.id))
	if unknown.is_empty():
		return false
	unknown.sort_custom(func(a: PotionDef, b: PotionDef) -> bool: return Items.of(a.id).value < Items.of(b.id).value)
	learn(unknown[rng.randi() % mini(unknown.size(), 4)].id)   # The simpler ones turn up first.
	return true


func to_dict() -> Dictionary:
	return {known = known.keys(), lore = lore.keys(), brewed = brewed.duplicate(), best = best.duplicate(), flask = flask.to_dict()}


func from_dict(d: Dictionary) -> void:
	for k: String in d.get("known", []):
		if Alchemy.potions().has(StringName(k)):
			known[StringName(k)] = true
	for k: String in d.get("lore", []):
		lore[StringName(k)] = true
	for k: String in d.get("brewed", {}):
		brewed[StringName(k)] = int(d.brewed[k])
	for k: String in d.get("best", {}):
		best[StringName(k)] = d.best[k]
	flask.from_dict(d.get("flask", {}))
