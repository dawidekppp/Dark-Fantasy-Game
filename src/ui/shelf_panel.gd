class_name ShelfPanel
extends GamePanel
## Arranging one shelf: choose a place, put goods on it from the pack or storeroom, set the price.

var fixture: ShelfFixture
var _places: GridContainer
var _goods := GamePanel.grid(6)
var _source := &"pack"
var _tabs := HBoxContainer.new()
var _price_box := VBoxContainer.new()


func fill() -> void:
	sub.text = "Pick a place, then click goods to put them there. Right click moves one"
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 30)
	body.add_child(h)
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 14)
	h.add_child(left)
	_places = GamePanel.grid(3)
	left.add_child(_places)
	_price_box.add_theme_constant_override("separation", 8)
	_price_box.custom_minimum_size = Vector2(390, 230)
	left.add_child(_price_box)
	var mid := VBoxContainer.new()
	mid.add_theme_constant_override("separation", 10)
	h.add_child(mid)
	_tabs.add_theme_constant_override("separation", 6)
	mid.add_child(_tabs)
	mid.add_child(GamePanel.scroll(_goods, 560, 584))
	card = ItemCard.new(290)
	h.add_child(card)
	refresh()


func _inventory() -> Inventory:
	return {pack = game.pack, storage = game.shop.storage, pantry = game.shop.pantry, cold = game.shop.cold}[String(_source)]


func refresh() -> void:
	GamePanel.clear(_places)
	for i in fixture.slots.size():
		var s := fixture.slots[i]
		var sl := ItemSlot.new(s, 122.0)
		sl.selected = i == fixture.focus
		sl.empty_text = "empty"
		sl.price = game.book.asking(s) if s else -1
		sl.hovered.connect(_hover)
		sl.clicked.connect(func(_x: ItemSlot, b: int, _sh: bool) -> void:
			if b == MOUSE_BUTTON_RIGHT and fixture.slots[i]:
				var one := fixture.take(i, 1)
				if game.pack.add(one) == 0:
					fixture.put(i, one)
			fixture.focus = i
			refresh())
		_places.add_child(sl)
	GamePanel.clear(_tabs)
	for t: Array in [[&"pack", "Pack"], [&"storage", "Storeroom"], [&"pantry", "Pantry"], [&"cold", "Cold chest"]]:
		var b := GamePanel.small_button(t[1], func() -> void:
			_source = t[0]
			refresh())
		b.disabled = _source == t[0]
		_tabs.add_child(b)
	if game.hands:
		_tabs.add_child(GamePanel.small_button("Put down the " + game.hands.def().title.to_lower(), func() -> void:
			if fixture.put(fixture.focus, game.hands) > 0:
				game.set_hands(null)
				game.sound(&"place")
			refresh()))
	show_stacks(_goods, _inventory(), _on_goods, 30, func(s: ItemStack) -> bool: return s.def().sellable and s.prep == &"")
	_show_price()


func _on_goods(slot: ItemSlot, button: int, _s: bool) -> void:
	var s := slot.stack
	if s == null:
		return
	var i := fixture.focus
	var cur := fixture.slots[i]
	if cur and not cur.can_merge(s):   # Occupied by something else: use the next free place.
		i = fixture.slots.find(null)
		if i < 0:
			game.world.hud.toast("Every place is taken.")
			return
		fixture.focus = i
	var part := s.copy(1 if button == MOUSE_BUTTON_RIGHT else s.count)
	var before := part.count
	fixture.put(i, part)
	if before - part.count > 0:
		_inventory().take(s, before - part.count)
		game.sound(&"place")
	else:
		game.world.hud.toast("This place is full.")
	refresh()


func _show_price() -> void:
	GamePanel.clear(_price_box)
	var s := fixture.slots[fixture.focus]
	if s == null:
		_price_box.add_child(UiKit.label("Empty place", 24, UiKit.DIM))
		return
	var book := game.book
	_price_box.add_child(UiKit.label(s.title(), 25, UiKit.GOLD, true))
	_price_box.add_child(ShelfPanel.price_row(book, s.id, refresh))
	var ask := book.asking(s)
	var fair := s.unit_value() * book.demand_of(s.id)
	var ratio := ask / maxf(fair, 0.5)
	var verdict := "A bargain" if ratio < 0.8 else ("A fair price" if ratio < 1.12 else ("On the dear side" if ratio < 1.4 else "Few will pay this"))
	var l := UiKit.label("%s quality sells at %d. %s." % [ItemStack.TIERS[s.tier()], ask, verdict], 20, UiKit.BONE)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 380
	_price_box.add_child(l)
	var d := book.demand_of(s.id)
	_price_box.add_child(UiKit.label("Demand: %s" % ("high today" if d > 1.12 else ("normal" if d > 0.88 else ("falling" if d > 0.7 else "the village has enough"))), 20, UiKit.DIM))
	_price_box.add_child(GamePanel.small_button("Take all back", func() -> void:
		fixture.take_back(fixture.focus)
		refresh()))


## Row with minus and plus for the plain-quality price of an item.
static func price_row(book: ShopBook, id: StringName, after: Callable) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	var big := maxi(roundi(book.usual_price(id) * 0.1), 1)
	for step: int in [-big, big]:
		if step > 0:
			var n := UiKit.label("%d" % book.price(id), 27, UiKit.GOLD)
			n.custom_minimum_size.x = 66
			n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			h.add_child(n)
		h.add_child(GamePanel.small_button("%+d" % step, func() -> void:
			book.set_price(id, book.price(id) + step)
			after.call(), 52))
	h.add_child(GamePanel.small_button("Reset", func() -> void:
		book.set_price(id, book.usual_price(id))
		after.call()))
	h.add_child(UiKit.label("usual %d" % book.usual_price(id), 19, UiKit.DIM))
	return h
