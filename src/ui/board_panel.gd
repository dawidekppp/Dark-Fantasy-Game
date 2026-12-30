class_name BoardPanel
extends GamePanel
## The notice board by the road: paid contracts and orders for the shop.

var page := "Contracts"
var _tabs := HBoxContainer.new()
var _list := VBoxContainer.new()
var _scroll: ScrollContainer


func fill() -> void:
	_tabs.add_theme_constant_override("separation", 6)
	body.add_child(_tabs)
	_list.add_theme_constant_override("separation", 14)
	_scroll = GamePanel.scroll(_list, 580, 1040)
	body.add_child(_scroll)
	refresh()


func refresh() -> void:
	GamePanel.clear(_tabs)
	GamePanel.clear(_list)
	sub.text = "%s   %d coins" % [ShopBook.RANKS[game.book.rank()], game.book.money]
	for t: String in ["Contracts", "Orders"]:
		var b := GamePanel.small_button(t, func() -> void:
			page = t
			_scroll.scroll_vertical = 0
			refresh(), 170)
		b.disabled = page == t
		_tabs.add_child(b)
	call("_show_" + page.to_lower())


func _heading(text: String) -> void:
	_list.add_child(UiKit.label(text, 25, UiKit.GOLD, true))


func _show_contracts() -> void:
	var c := game.contracts
	_heading("Yours, %d of %d" % [c.taken.size(), Contracts.MAX_TAKEN])
	if c.taken.is_empty():
		_list.add_child(UiKit.label("Nothing taken. Choose from the notes below.", 20, UiKit.DIM))
	for e in c.taken:
		contract_row(_list, game, e, refresh)
	_heading("On the board")
	if c.offers.is_empty():
		_list.add_child(UiKit.label("No notes today. New ones are pinned up in the morning.", 20, UiKit.DIM))
	for e in c.offers:
		contract_row(_list, game, e, refresh, true)


## One contract with its buttons. Also used by the journal.
static func contract_row(page_box: Control, g: Gameplay, c: Dictionary, redo: Callable, offer := false, at_board := true) -> void:
	var h := StaffList._row(page_box)
	var ic := MarkIcon.new()
	ic.what = {supply = "house", hunt = "swords", survey = "tower"}[c.kind]
	h.add_child(ic)
	var v := VBoxContainer.new()
	v.custom_minimum_size.x = 640
	h.add_child(v)
	var left := int(c.until) - g.world.env.day
	v.add_child(UiKit.label("%s: %s" % [g.contracts.title(c), g.contracts.describe(c)], 22, UiKit.MOSS if c.done else UiKit.BONE))
	StaffList._text(v, g.contracts.hint(c), 640, UiKit.DIM, 19)
	v.add_child(UiKit.label("%d coins from %s. %s" % [int(c.coins), c.from, "Done, waiting for payment." if c.done else ("Last day." if left <= 0 else "%d days left." % left)], 19, UiKit.GOLD if c.done else UiKit.DIM))
	if offer:
		var b := GamePanel.small_button("Take it", func() -> void:
			g.contracts.take(c)
			g.sound(&"page")
			redo.call(), 130)
		b.disabled = g.contracts.taken.size() >= Contracts.MAX_TAKEN
		h.add_child(b)
	elif c.done and at_board:
		h.add_child(GamePanel.small_button("Collect", func() -> void:
			g.contracts.claim(c)
			redo.call(), 130))
	else:
		if c.has("place"):
			var on: bool = g.chart.target.get("place", "") == c.place
			h.add_child(GamePanel.small_button("On compass" if on else "Track", func() -> void:
				g.chart.track_place(c.place)
				redo.call(), 130))
		if not c.done:
			h.add_child(GamePanel.small_button("Give up", func() -> void:
				g.contracts.drop(c)
				redo.call(), 110))


func _show_orders() -> void:
	var book := game.book
	_list.add_child(UiKit.label("Goods from your pack count.", 20, UiKit.DIM))
	if book.orders.is_empty():
		_list.add_child(UiKit.label("No orders today. More people write as your name grows.", 21, UiKit.DIM))
	for o: Dictionary in book.orders:
		var id := StringName(o.item)
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 18)
		h.add_child(ItemSlot.new(ItemStack.make(id, int(o.n), maxf(int(o.tier) * 0.2 + 0.1, 0.1))))
		var v := VBoxContainer.new()
		v.custom_minimum_size.x = 660
		v.add_child(UiKit.label(o.name, 24, UiKit.GOLD, true))
		var q := "" if int(o.tier) < 2 else ", %s quality or better" % ItemStack.TIERS[int(o.tier)].to_lower()
		v.add_child(UiKit.label("Needs %d x %s%s" % [int(o.n), Items.of(id).title.to_lower(), q], 21))
		var left := int(o.until) - game.world.env.day
		v.add_child(UiKit.label("Pays %d coins. %s" % [int(o.coins), "Today is the last day." if left <= 0 else "%d days left." % left], 20, UiKit.DIM))
		h.add_child(v)
		var b := GamePanel.small_button("Hand over", func() -> void:
			if book.fulfil(o, game.pack):
				game.count("orders")
				game.sound(&"coins")
				ui.sale(int(o.coins))
			refresh(), 150)
		b.disabled = not book.order_ready(o, game.pack)
		h.add_child(b)
		_list.add_child(h)


class MarkIcon extends Control:
	var what := "house"
	var ink := UiKit.GOLD

	func _init(px := 46.0) -> void:
		custom_minimum_size = Vector2(px, px)
		size_flags_vertical = SIZE_SHRINK_CENTER
		mouse_filter = MOUSE_FILTER_IGNORE

	func _draw() -> void:
		PlaceInfo.draw(self, what, size * 0.5, size.x * 0.34, ink)
