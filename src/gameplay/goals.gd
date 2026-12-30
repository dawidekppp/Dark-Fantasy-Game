class_name Goals
extends Node
## Guided goals in five chapters. They lead through the whole loop once and pay a little for each step.
## Every goal looks at real numbers of the game, so nothing can be ticked without doing it.

signal reached(id: String)

## id, text, hint, amount, coins
const CHAPTERS := [
	["A hut by the road", [
		["fell", "Fell a tree", "Hold the use key at a trunk at the edge of the wood. Logs go to the pile of building timber.", 1, 15],
		["gather", "Gather 5 wild plants or mushrooms", "Morels and herbs grow under the trees around your land. Look at one and press the use key.", 5, 15],
		["cook", "Cook a dish", "The pot hangs over the fire beside the hut, the board stands next to it.", 1, 20],
		["stock", "Put 3 different goods on the shelves", "Look at a shelf and use it.", 3, 15],
		["sell", "Sell 5 pieces", "Turn the sign at the door. Few people pass, so speak to those who stop and look.", 5, 30],
	]],
	["Breaking ground", [
		["build", "Build something on your land", "Press the building key or use the plans on the table east of the hut. Pay, mark the place, then hammer.", 1, 40],
		["journey", "Come home from an expedition", "The WYRUSZ signpost stands by the road. Pack food and leave room for finds.", 1, 60],
		["chests", "Open 3 chests on expeditions", "Ruins and old houses hide them.", 3, 50],
		["hunt", "Bring down 3 animals", "Left mouse strikes, right mouse dodges, and an animal that has not noticed you is hit harder.", 3, 40],
		["order", "Fulfil an order from the board", "Notes hang on the board beside the counter.", 1, 25],
	]],
	["A house of trade", [
		["shop", "Replace the hut with a real shop", "The wayside shop has more shelves and a proper counter. Find it in the building plans.", 1, 100],
		["kitchen", "Build a cookhouse", "With a stove and an oven you can bake and roast.", 1, 60],
		["works", "Run a workplace", "A field, a sawmill or a workshop turns raw goods into something people pay for.", 1, 60],
		["contracts", "Complete 3 contracts", "They hang on the big board by the road.", 3, 80],
		["rank", "Become a trusted shop", "Happy customers, orders and contracts raise your name.", 2, 80],
	]],
	["More than one pair of hands", [
		["hire", "Hire somebody", "Build a cottage. People looking for work come by and wait at the board.", 1, 60],
		["brew", "Brew a potion", "The bench stands in the alchemy house.", 1, 60],
		["upgrades", "Buy 3 improvements", "In the ledger on the counter.", 3, 60],
		["land", "Buy more land", "In the building plans.", 1, 100],
		["five", "Raise 6 buildings", "Decoration does not count.", 6, 150],
	]],
	["Lord of the valley", [
		["masterwork", "Cook something superb", "Fresh goods, careful cuts, the right heat.", 1, 120],
		["upper", "Give your shop an upper floor", "The last and largest of the shop buildings.", 1, 250],
		["journeys", "Come home from 8 expeditions", "Farther regions hold rarer things.", 8, 200],
		["monsters", "Defeat a Fenmaw, an Ashback, a Hollow or a Hoarback", "Nests and ruins have owners. Bring draughts, food and patience.", 1, 250],
		["renown", "Become a renowned house", "The best there is.", 4, 500],
	]],
]

var game: Gameplay
var done: Dictionary[String, bool] = {}
var _timer := 2.0


func setup(g: Gameplay) -> void:
	game = g


## How far a goal is, in the same unit as its amount.
func value(id: String) -> int:
	var t := game.tally
	match id:
		"gather": return t.get("gathered", 0)
		"cook": return game.cooked.values().reduce(func(a: int, b: int) -> int: return a + b, 0)
		"stock": return game.shop.stock_kinds()
		"sell": return game.book.sold.values().reduce(func(a: int, b: Dictionary) -> int: return a + int(b.n), 0)
		"order": return t.get("orders", 0)
		"fell": return t.get("felled", 0)
		"build", "five": return game.property.built_count()
		"journey", "journeys": return t.get("returns", 0)
		"chests": return t.get("chests", 0)
		"shop": return 1 if game.book.tier >= 1 else 0
		"upper": return 1 if game.book.tier >= 2 else 0
		"kitchen": return 1 if game.property.find("cookhouse") else 0
		"land": return game.property.land
		"hunt": return t.get("kills", 0)
		"rank", "renown": return game.book.rank()
		"brew": return game.alchemy.brewed.values().reduce(func(a: int, b: int) -> int: return a + b, 0)
		"contracts": return game.contracts.finished
		"upgrades": return game.book.upgrades.size()
		"hire": return maxi(game.production.staff().size(), t.get("hired", 0))
		"masterwork": return 1 if game.best.values().any(func(q: float) -> bool: return ItemStack.tier_of(q) == 4) else 0
		"works": return game.production.works.values().filter(func(w: Workplace) -> bool: return w.owned and w.id != "kitchen").size()
		"monsters": return ["fenmaw", "ashback", "hollow", "hoarback"].reduce(func(a: int, k: String) -> int: return a + int(game.beasts.get(k, 0)), 0)
	return 0


## Chapter that is open now. All goals of a chapter open the next one.
func chapter() -> int:
	for i in CHAPTERS.size():
		if CHAPTERS[i][1].any(func(g: Array) -> bool: return not done.has(g[0])):
			return i
	return CHAPTERS.size()


## First open goal, or an empty array.
func next() -> Array:
	var c := chapter()
	if c < CHAPTERS.size():
		for g: Array in CHAPTERS[c][1]:
			if not done.has(g[0]):
				return g
	return []


func line() -> String:
	var g := next()
	if g.is_empty():
		return ""
	return g[1] + ("   %d / %d" % [mini(value(g[0]), g[3]), g[3]] if g[3] > 1 and not g[0] in ["rank", "renown"] else "")


func _process(delta: float) -> void:
	_timer -= delta
	if game == null or _timer > 0.0 or not game.world.ready_to_play:
		return
	_timer = 1.0
	check()


func check(tell := true) -> void:
	for i in mini(chapter() + 1, CHAPTERS.size()):
		for g: Array in CHAPTERS[i][1]:
			if not done.has(g[0]) and value(g[0]) >= g[3]:
				done[g[0]] = true
				if tell:
					game.earn(g[4])
					game.ui.sale(g[4])
					game.sound(&"goal")
					game.ui.notice("Done: %s" % g[1])
				reached.emit(g[0])
				if tell and i < CHAPTERS.size() - 1 and chapter() == i + 1:
					game.world.hud.announce(CHAPTERS[i + 1][0], "A new chapter in your journal, %s" % Settings.key_name("journal"))
				return   # One at a time, so each gets noticed.


func to_dict() -> Dictionary:
	return {done = done.keys()}


func from_dict(d: Dictionary) -> void:
	for id: String in d.get("done", []):
		done[id] = true
