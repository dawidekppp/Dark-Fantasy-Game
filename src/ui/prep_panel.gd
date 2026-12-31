class_name PrepPanel
extends GamePanel
## The preparation table. Ingredients come out of the stores onto the table, the table shows what could become of them,
## and tasting them together gives clues to dishes nobody has written down yet. Nothing is cooked here: laid out goods
## go to the cutting board, the bowl or a fire next.

const PLACES := 8

var tray := Inventory.new("On the table", 40.0)
var _from: Inventory
var _homes := {}                   ## Stack id -> store it came from.
var _stock: StackList
var _tray: StackList
var _tabs := HBoxContainer.new()
var _side := VBoxContainer.new()
var _only_ready := false


func fill() -> void:
	sub.text = "Lay things out, see what goes together, then take them to the fire"
	tray.max_stacks = PLACES
	_tabs.add_theme_constant_override("separation", 6)
	body.add_child(_tabs)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 24)
	body.add_child(h)
	_from = game.shop.pantry
	_stock = StackList.new(self, 5, 470, true)
	_stock.keep = func(s: ItemStack) -> bool: return (s.def().food != &"" and not s.def().food in [&"dish", &"drink"]) or s.id in [&"bone", &"tallow", &"frost_crystal"]
	_stock.picked.connect(func(sl: ItemSlot, b: int, sh: bool) -> void:
		if sl.stack:
			_lay(sl.stack, 1 if b == MOUSE_BUTTON_RIGHT or not sh else sl.stack.count))
	_stock.dropped.connect(func(d: Dictionary, _onto: ItemSlot) -> void:
		if d.from == tray:
			_back(d.stack, int(d.n))
		refresh())
	h.add_child(_stock)
	var mid := VBoxContainer.new()
	mid.add_theme_constant_override("separation", 10)
	h.add_child(mid)
	_tray = StackList.new(self, 4, 196)
	_tray.min_slots = PLACES
	_tray.inv = tray
	_tray.bare = true
	_tray.picked.connect(func(sl: ItemSlot, b: int, _sh: bool) -> void:
		if sl.stack:
			_back(sl.stack, 1 if b == MOUSE_BUTTON_RIGHT else sl.stack.count)
			refresh())
	_tray.dropped.connect(func(d: Dictionary, _onto: ItemSlot) -> void:
		if d.from is Inventory and d.from != tray:
			_lay(d.stack, int(d.n)))
	mid.add_child(_tray)
	_side.add_theme_constant_override("separation", 8)
	_side.custom_minimum_size = Vector2(400, 330)
	mid.add_child(_side)
	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 8)
	h.add_child(right)
	right.add_child(UiKit.label("Dishes you know", 24, UiKit.GOLD, true))
	var ready := CheckBox.new()
	ready.text = "Only what I can make now"
	ready.focus_mode = Control.FOCUS_NONE
	ready.toggled.connect(func(on: bool) -> void:
		_only_ready = on
		_show_known())
	right.add_child(ready)
	_known.add_theme_constant_override("separation", 5)
	right.add_child(GamePanel.scroll(_known, 470, 330))
	refresh()


var _known := VBoxContainer.new()


func _exit_tree() -> void:
	for s: ItemStack in tray.stacks.duplicate():
		_back(s, s.count)


func refresh() -> void:
	GamePanel.clear(_tabs)
	for inv in game.shop.kitchen.larders():
		var b := GamePanel.small_button("Pack" if inv == game.pack else inv.title, func() -> void:
			_from = inv
			refresh())
		b.disabled = inv == _from
		_tabs.add_child(b)
	_stock.name_shown = "Pack" if _from == game.pack else ""
	_stock.inv = _from
	_stock.refresh()
	_tray.refresh()
	_show_outcome()
	_show_known()


func _lay(s: ItemStack, n: int) -> void:
	for inv in game.shop.kitchen.larders():
		if s in inv.stacks:
			_homes[s.id] = inv
			if inv.move_to(tray, s, n) == 0:
				game.world.hud.toast("The table is full.")
			game.sound(&"place")
			break
	refresh()


func _back(s: ItemStack, n: int) -> void:
	for inv: Inventory in [_homes.get(s.id, game.shop.pantry), game.shop.pantry, game.pack, game.shop.storage, game.shop.delivery]:
		if s in tray.stacks and n > 0:
			n -= tray.move_to(inv, s, n)


func _line(t: String, c := UiKit.BONE, px := 20) -> void:
	var l := UiKit.label(t, px, c)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 390
	_side.add_child(l)


## Places a recipe can be made in that exist here.
func _spots(r: RecipeDef) -> Array[String]:
	var k := game.shop.kitchen
	var out: Array[String] = []
	for spot: String in k.vessels:
		var v: KitchenVessel = k.vessels[spot]
		if k.has_station(spot) and (v.kind == r.vessel or String(v.kind) in r.also):
			out.append(spot)
	return out


func _show_outcome() -> void:
	GamePanel.clear(_side)
	if tray.stacks.is_empty():
		_line("Pick ingredients from a store, or let a dish on the right lay itself out.", UiKit.DIM)
		return
	var shown := {}
	for kind: StringName in [&"pot", &"grill", &"pan", &"oven", &"bowl"]:
		var r := Recipes.find(kind, tray.stacks)
		if r == null or shown.has(r.id):
			continue
		shown[r.id] = true
		if game.known.has(r.id):
			_line("%s, %s" % [r.title, RecipeDef.VESSEL_NAMES[String(kind)].to_lower()], UiKit.GOLD, 23)
		else:
			_line("This could become something new. Try the %s." % RecipeDef.VESSEL_NAMES[String(kind)].to_lower(), UiKit.TIDE)
		var raw := _uncut(r)
		if not raw.is_empty():
			_line("Cut first: %s" % ", ".join(raw), UiKit.DIM)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		if not raw.is_empty():
			row.add_child(GamePanel.small_button("To the board", func() -> void: ui.open_station("board")))
		for spot in _spots(r):
			var v: KitchenVessel = game.shop.kitchen.vessels[spot]
			var b := GamePanel.small_button(StationView.TITLES[spot], _carry_to.bind(spot))
			b.disabled = not v.contents.is_empty()
			b.tooltip_text = "Something is in it already" if b.disabled else "Put everything in"
			row.add_child(b)
		if _spots(r).is_empty():
			_line("You have no %s yet." % RecipeDef.VESSEL_NAMES[String(r.vessel)].to_lower(), UiKit.DIM)
		_side.add_child(row)
		if shown.size() >= 2:
			break
	if shown.is_empty():
		_line("No dish yet. Something is missing, or it does not belong together.", UiKit.BONE)
	var taste := GamePanel.small_button("Taste them together", _taste, 220)
	taste.tooltip_text = "Uses up one piece of each. You may find out what belongs in a dish you do not know."
	taste.disabled = tray.stacks.size() < 2
	_side.add_child(taste)
	if _word != "":
		_line(_word, UiKit.MOSS)


var _word := ""


func _uncut(r: RecipeDef) -> Array[String]:
	var out: Array[String] = []
	for s in tray.stacks:
		if s.prep == &"" and &"chop" in s.def().prep and (r.need + r.extra).any(func(p: Dictionary) -> bool: return p.get("prep", "") == "chop" and RecipeDef.fits(p, s.id)):
			out.append(s.def().title.to_lower())
	return out


func _carry_to(spot: String) -> void:
	var v: KitchenVessel = game.shop.kitchen.vessels[spot]
	for s: ItemStack in tray.stacks.duplicate():
		while s.count > 0 and s in tray.stacks and v.accepts(s):
			v.add(tray.take(s, 1))
	ui.open_station(spot)


func _taste() -> void:
	_word = game.taste(tray.stacks)
	for s: ItemStack in tray.stacks.duplicate():
		if s.id != &"water":
			tray.take(s, 1)
	game.sound(&"eat")
	refresh()


## Everything a dish needs in the stores, cut pieces first. `out` receives [inventory, stack, n].
func gather(r: RecipeDef, out: Array = []) -> bool:
	var used := {}
	for p: Dictionary in r.need + r.extra:
		var left := int(p.n)
		for want_cut: bool in ([true, false] if p.has("prep") else [false, true]):
			for inv in game.shop.kitchen.larders():
				for s in inv.stacks:
					var free: int = s.count - int(used.get(s, 0))
					if left > 0 and free > 0 and s.fresh > 0.2 and (s.prep == &"chop") == want_cut and s.prep != &"grind" and RecipeDef.fits(p, s.id):
						var n := mini(left, free)
						used[s] = int(used.get(s, 0)) + n
						left -= n
						out.append([inv, s, n])
		if left > 0 and p in r.need:
			if p.any == ["water"]:   # The barrel stands beside the table.
				out.append([null, null, left])
				continue
			return false
	return true


func _lay_out(r: RecipeDef) -> void:
	for s: ItemStack in tray.stacks.duplicate():
		_back(s, s.count)
	var list := []
	if not gather(r, list):
		return
	for e: Array in list:
		if e[0] == null:
			tray.add(ItemStack.make(&"water", e[2], 0.5))
			_homes[&"water"] = game.shop.pantry
		else:
			_homes[e[1].id] = e[0]
			e[0].move_to(tray, e[1], e[2])
	game.sound(&"place")
	_word = ""
	refresh()


func _show_known() -> void:
	GamePanel.clear(_known)
	for r in Recipes.all().values():
		if not game.known.has(r.id):
			continue
		var can := gather(r) and not _spots(r).is_empty()
		if _only_ready and not can:
			continue
		var b := GamePanel.small_button("  " + r.title, _lay_out.bind(r), 306)
		b.icon = Items.icon(r.id)
		b.expand_icon = true
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size.y = 46
		b.disabled = not can
		b.tooltip_text = "\n".join(r.need.map(RecipeDef.part_text))
		_known.add_child(b)
	if _known.get_child_count() == 0:
		var l := UiKit.label("Nothing can be made from what is in the stores.", 20, UiKit.DIM)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_known.add_child(l)
