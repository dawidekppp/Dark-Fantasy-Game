class_name TradePanel
extends GamePanel
## Buying and selling with a trader outside the village, and handing over contract goods.

var outpost: Outpost
var trader: Villager
var _from := 0
var _sources := HBoxContainer.new()
var _mine := GamePanel.grid(5)
var _theirs := GamePanel.grid(5)
var _deal := UiKit.label("", 20, UiKit.MOSS)
var _jobs := VBoxContainer.new()


func fill() -> void:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 26)
	body.add_child(_jobs)
	body.add_child(h)
	for e: Array in [["Your goods", _mine, _sources], ["For sale", _theirs, null]]:
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 10)
		v.add_child(e[2] if e[2] else UiKit.label(e[0], 21))
		if e[2]:
			(e[2] as Control).add_theme_constant_override("separation", 6)
		v.add_child(GamePanel.scroll(e[1], 440, 488))
		h.add_child(v)
	card = ItemCard.new(300)
	h.add_child(card)
	_deal.text = "Click to sell or buy one, Shift and click for five. Gold frames mark what they pay well for."
	body.add_child(_deal)
	refresh()


func refresh() -> void:
	var sources := game.outposts.sources(trader.global_position)
	_from = mini(_from, sources.size() - 1)
	sub.text = "They have %d coins left. You have %d." % [outpost.purse, game.book.money]
	GamePanel.clear(_sources)
	for i in sources.size():
		var b := GamePanel.small_button(sources[i].title, func() -> void:
			_from = i
			refresh(), 120)
		b.disabled = i == _from
		_sources.add_child(b)
	show_stacks(_mine, sources[_from], _sell, 20)
	for sl: ItemSlot in _mine.get_children():
		if sl.stack:
			var o := outpost.offer(sl.stack)
			sl.modulate.a = 1.0 if o > 0 else 0.35
			sl.selected = o > 0 and outpost.wants(sl.stack.id)
			sl.queue_redraw()
	GamePanel.clear(_theirs)
	for id in outpost.stock:
		var sl := ItemSlot.new(ItemStack.make(id, outpost.stock[id], 0.55))
		sl.clicked.connect(_buy)
		sl.hovered.connect(_hover_theirs)
		_theirs.add_child(sl)
	GamePanel.clear(_jobs)
	for c in game.contracts.for_place(outpost.id):
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 16)
		row.add_child(UiKit.label("Contract: %s" % game.contracts.describe(c), 21, UiKit.GOLD))
		var b := GamePanel.small_button("Hand over", func() -> void:
			game.contracts.deliver(c, trader.global_position)
			trader.play_gesture("nod")
			refresh(), 150)
		b.disabled = not game.contracts.can_deliver(c, trader.global_position)
		row.add_child(b)
		_jobs.add_child(row)


func _hover(slot: ItemSlot, on: bool) -> void:
	super(slot, on)
	if on and slot.stack:
		var o := outpost.offer(slot.stack)
		_deal.text = "They do not want this." if o <= 0 else ("They pay %d coins for one%s." % [o, ", more than most" if outpost.wants(slot.stack.id) else ""] if o <= outpost.purse else "Worth %d coins to them, but they cannot pay it now." % o)


func _hover_theirs(slot: ItemSlot, on: bool) -> void:
	super._hover(slot, on)
	if on and slot.stack:
		_deal.text = "%d coins for one. Usually %d." % [outpost.price_to_buy(slot.stack.id), game.book.usual_price(slot.stack.id)]


func _sell(slot: ItemSlot, _b: int, shift: bool) -> void:
	var inv := game.outposts.sources(trader.global_position)[_from]
	if slot.stack == null or slot.stack not in inv.stacks:
		return
	var had := slot.stack.count
	var paid := outpost.buy_from(inv, slot.stack, 5 if shift else 1)
	if paid > 0:
		game.earn(paid)
		game.count("traded", had - slot.stack.count)
		game.sound(&"coins")
		trader.play_gesture("nod")
	else:
		trader.play_gesture("refuse")
	refresh()


func _buy(slot: ItemSlot, _b: int, shift: bool) -> void:
	var inv := game.outposts.sources(trader.global_position)[_from]
	var id := slot.stack.id
	var n := 0
	for i in mini(5 if shift else 1, outpost.stock.get(id, 0)):
		var cost := outpost.price_to_buy(id)
		if game.book.money < cost:
			game.world.hud.toast("Not enough coins.")
			break
		if inv.add(ItemStack.make(id, 1, game.rng.randf_range(0.45, 0.7))) == 0:
			game.world.hud.toast("No room.")
			break
		game.book.spend(cost)
		outpost.purse += cost
		outpost.stock[id] -= 1
		n += 1
	if outpost.stock.get(id, 0) <= 0:
		outpost.stock.erase(id)
	if n > 0:
		game.sound(&"coins")
	refresh()
