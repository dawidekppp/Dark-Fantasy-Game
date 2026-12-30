class_name OrdersPanel
extends GamePanel
## Notes on the order board: who wants what, until when, for how much.

var _list := VBoxContainer.new()


func fill() -> void:
	sub.text = "Goods from your pack count"
	_list.add_theme_constant_override("separation", 14)
	body.add_child(GamePanel.scroll(_list, 460, 900))
	refresh()


func refresh() -> void:
	GamePanel.clear(_list)
	var book := game.book
	if book.orders.is_empty():
		_list.add_child(UiKit.label("No notes today. New ones are pinned up in the morning, more of them as your name grows.", 21, UiKit.DIM))
	for o: Dictionary in book.orders:
		var id := StringName(o.item)
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 18)
		h.add_child(ItemSlot.new(ItemStack.make(id, int(o.n), maxf(int(o.tier) * 0.2 + 0.1, 0.1))))
		var v := VBoxContainer.new()
		v.custom_minimum_size.x = 540
		v.add_child(UiKit.label(o.name, 24, UiKit.GOLD, true))
		var q := "" if int(o.tier) < 2 else ", %s quality or better" % ItemStack.TIERS[int(o.tier)].to_lower()
		v.add_child(UiKit.label("Needs %d x %s%s" % [int(o.n), Items.of(id).title.to_lower(), q], 21))
		var left := int(o.until) - game.world.env.day
		v.add_child(UiKit.label("Pays %d coins. %s" % [int(o.coins), "Today is the last day." if left <= 0 else "%d days left." % left], 20, UiKit.DIM))
		h.add_child(v)
		var b := GamePanel.small_button("Hand over", func() -> void:
			if book.fulfil(o, game.pack):
				game.sound(&"coins")
				ui.sale(int(o.coins))
			refresh(), 150)
		b.disabled = not book.order_ready(o, game.pack)
		h.add_child(b)
		_list.add_child(h)
