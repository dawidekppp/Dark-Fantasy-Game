class_name ShelfPanel
extends GamePanel
## Arranging one shelf: choose a place, put goods on it from the pack or storeroom, set the price.

var fixture: ShelfFixture
var _places: GridContainer
var _goods: StackList
var _source: Inventory
var _tabs := HBoxContainer.new()
var _price_box := VBoxContainer.new()


func fill() -> void:
	sub.text = "Drag goods onto a place, or pick a place and click goods. Right click moves one"
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 30)
	body.add_child(h)
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 14)
	h.add_child(left)
	_places = GamePanel.grid(2 if fixture.slots.size() == 4 else 3)
	left.add_child(_places)
	left.add_child(GamePanel.small_button("Fill up from the stores", func() -> void:
		var n := fixture.refill()
		game.world.hud.toast("%d pieces put out." % n if n > 0 else "The stores have no more of what stood here.")
		game.sound(&"place")
		refresh()))
	_price_box.add_theme_constant_override("separation", 8)
	_price_box.custom_minimum_size = Vector2(390, 300)
	left.add_child(_price_box)
	var mid := VBoxContainer.new()
	mid.add_theme_constant_override("separation", 10)
	h.add_child(mid)
	_tabs.add_theme_constant_override("separation", 6)
	mid.add_child(_tabs)
	_source = game.pack
	_goods = StackList.new(self, 6, 500, true)
	_goods.min_slots = 30
	_goods.keep = func(s: ItemStack) -> bool: return s.def().sellable and s.prep == &""
	_goods.picked.connect(_on_goods)
	_goods.dropped.connect(func(d: Dictionary, onto: ItemSlot) -> void:
		StackList.carry(game, d, _source, onto)
		refresh())
	mid.add_child(_goods)
	card = ItemCard.new(290)
	h.add_child(card)
	refresh()


func _inventory() -> Inventory:
	return _source


## Goods let go over a place: from a store, or from another place of a shelf.
func _drop_on(i: int, d: Dictionary) -> void:
	fixture.focus = i
	var s: ItemStack = d.stack
	if d.has("fixture"):
		if d.fixture == fixture and int(d.place) == i:
			return
		var from: ShelfFixture = d.fixture
		var got := from.take(int(d.place), int(d.n))
		var there := fixture.take(i, 9999) if fixture.slots[i] and not fixture.slots[i].can_merge(got) else null
		fixture.put(i, got)
		if there:   # The two change places.
			from.put(int(d.place), there)
			if there.count > 0:
				game.shop.storage.add(there)
		if got.count > 0:
			from.put(int(d.place), got)
	elif d.from and s in d.from.stacks:
		if fixture.slots[i] and not fixture.slots[i].can_merge(s):
			var back := fixture.take(i, 9999)
			d.from.add(back)
			if back.count > 0:
				fixture.put(i, back)
				game.world.hud.toast("No room to put the old goods.")
				return
		var part := s.copy(int(d.n))
		var n := fixture.put(i, part)
		if n > 0:
			d.from.take(s, n)
		elif not s.def().sellable or s.prep != &"":
			game.world.hud.toast("Nobody would buy that.")
	game.sound(&"place")
	refresh()


func refresh() -> void:
	GamePanel.clear(_places)
	for i in fixture.slots.size():
		var s := fixture.slots[i]
		var sl := ItemSlot.new(s, 122.0)
		sl.selected = i == fixture.focus
		sl.empty_text = "empty" if fixture.wish[i] == &"" else Items.of(fixture.wish[i]).title
		sl.fixture = fixture
		sl.place = i
		sl.dropped.connect(func(d: Dictionary, _onto: ItemSlot) -> void: _drop_on(i, d))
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
	for inv: Inventory in ([game.pack] as Array[Inventory]) + game.shop.all_stores():
		var b := GamePanel.small_button("Pack" if inv == game.pack else inv.title, func() -> void:
			_source = inv
			refresh())
		b.disabled = _source == inv
		_tabs.add_child(b)
	if game.hands:
		_tabs.add_child(GamePanel.small_button("Put down the " + game.hands.def().title.to_lower(), func() -> void:
			if fixture.put(fixture.focus, game.hands) > 0:
				game.set_hands(null)
				game.sound(&"place")
			refresh()))
	_goods.inv = _source
	_goods.name_shown = "Pack" if _source == game.pack else ""
	_goods.refresh()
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
	var pay := book.share_who_pay(s, fixture.allure(s))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.add_child(UiKit.label("Would pay it", 20, UiKit.DIM))
	row.add_child(GamePanel.bar(pay, UiKit.MOSS if pay > 0.6 else (UiKit.GOLD if pay > 0.3 else UiKit.BLOOD), 150))
	row.add_child(UiKit.label("%d in 10" % roundi(pay * 10.0), 20, UiKit.BONE))
	_price_box.add_child(row)
	var cost := ShelfPanel.cost_of(s.id)
	if cost > 0.0:
		_price_box.add_child(UiKit.label("What went into it is worth about %d" % ceili(cost), 20, UiKit.DIM))
	var d := book.demand_of(s.id)
	_price_box.add_child(UiKit.label("Demand: %s" % ("high today" if d > 1.12 else ("normal" if d > 0.88 else ("falling" if d > 0.7 else "people have enough"))), 20, UiKit.DIM))
	_price_box.add_child(GamePanel.small_button("Take all back", func() -> void:
		fixture.take_back(fixture.focus)
		refresh()))


## Value of the plainest ingredients for one piece, 0 when it is not made from anything.
static func cost_of(id: StringName) -> float:
	for c: CraftDef in WorksData.crafts().values():
		if c.id == id and c.works not in ["field", "greenhouse"]:
			var sum := 0.0
			for p in c.parts:
				var low := INF
				for k: StringName in Items.all():
					if k != &"water" and RecipeDef.fits(p, k):
						low = minf(low, Items.of(k).value)
				sum += (low if low < INF else 0.0) * int(p.n)
			return sum / c.makes
	return 0.0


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
