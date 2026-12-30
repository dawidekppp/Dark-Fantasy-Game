class_name Goals
extends Node
## Guided goals in four chapters. They lead through the whole loop once and pay a little for each step.
## Every goal looks at real numbers of the game, so nothing can be ticked without doing it.

signal reached(id: String)

## id, text, hint, amount, coins
const CHAPTERS := [
	["Opening the shop", [
		["gather", "Gather 5 wild plants or mushrooms", "Morels and herbs grow under the trees outside the fence. Look at one and press the use key.", 5, 15],
		["cook", "Cook a dish", "The stove, board and oven stand in the kitchen behind the shop.", 1, 20],
		["stock", "Put 3 different goods on the shelves", "Look at a shelf and use it.", 3, 15],
		["sell", "Sell 5 pieces", "Turn the sign at the door and serve people at the counter.", 5, 25],
		["order", "Fulfil an order from the board", "Notes hang on the board beside the counter.", 1, 25],
	]],
	["Beyond the fence", [
		["places", "Discover 5 places", "Old roads lead to most of them. The map shows what you heard of.", 5, 40],
		["hunt", "Bring down 3 animals", "Left mouse strikes, right mouse dodges, and an animal that has not noticed you is hit harder.", 3, 40],
		["view", "Look out from a tower", "Watchtowers, lighthouses and the castle wall show the land around.", 1, 40],
		["boat", "Row a boat", "Boats lie at landings on the lakes and at the jetties of fishing hamlets.", 1, 30],
		["trade", "Trade 10 goods in a hamlet or camp", "They pay a third more for what they cannot make.", 10, 60],
	]],
	["A name in the region", [
		["rank", "Become a trusted shop", "Happy customers, orders and contracts raise your name.", 2, 80],
		["brew", "Brew a potion", "The alchemy bench stands in the apothecary.", 1, 50],
		["contracts", "Complete 3 contracts", "The big board on the square, east of your door.", 3, 80],
		["upgrades", "Buy 3 improvements", "In the ledger on the counter.", 3, 60],
		["hire", "Hire somebody", "Speak to people in the village and offer them work.", 1, 60],
	]],
	["Keeper of Hollowmere", [
		["masterwork", "Cook something superb", "Fresh goods, careful cuts, the right heat.", 1, 120],
		["works", "Run 3 workplaces", "Each has its own notice board where the lease is signed.", 3, 150],
		["projects", "Finish 3 village projects", "The board on the square lists what the village needs.", 3, 200],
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
		"places": return game.world.places.found.keys().filter(func(k: String) -> bool: return k != "settlement").size()
		"hunt": return t.get("kills", 0)
		"view": return game.chart.viewed.size()
		"boat": return t.get("rowed", 0)
		"trade": return t.get("traded", 0)
		"rank", "renown": return game.book.rank()
		"brew": return game.alchemy.brewed.values().reduce(func(a: int, b: int) -> int: return a + b, 0)
		"contracts": return game.contracts.finished
		"upgrades": return game.book.upgrades.size()
		"hire": return maxi(game.production.staff().size(), t.get("hired", 0))
		"masterwork": return 1 if game.best.values().any(func(q: float) -> bool: return ItemStack.tier_of(q) == 4) else 0
		"works": return game.production.works.values().filter(func(w: Workplace) -> bool: return w.owned and w.id != "kitchen").size()
		"projects": return game.property.built_count()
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
