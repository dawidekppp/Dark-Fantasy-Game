class_name TransferPanel
extends GamePanel
## Moves goods between the pack and a chest, rack, crate or cart, or from one store of the shop to the next.
## Click = whole stack, shift = half, right click = one piece, or drag.

var other: Inventory
var _mine: StackList
var _theirs: StackList
var _tabs := HBoxContainer.new()


func fill() -> void:
	sub.text = "Drag, or click a stack. Shift takes half, right click takes one"
	_tabs.add_theme_constant_override("separation", 6)
	body.add_child(_tabs)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 26)
	body.add_child(h)
	_mine = StackList.new(self, 5, 470, true)
	_mine.name_shown = "Pack"
	_theirs = StackList.new(self, 5, 470, true)
	for mine: bool in [true, false]:
		var l := _mine if mine else _theirs
		l.picked.connect(_move.bind(mine))
		l.dropped.connect(func(d: Dictionary, onto: ItemSlot) -> void:
			StackList.carry(game, d, l.inv, onto)
			refresh())
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		if mine:
			row.add_child(_hint(GamePanel.small_button("Put all in", func() -> void: _all(game.pack, other)), "Everything that fits goes into this store."))
			row.add_child(_hint(GamePanel.small_button("Add to stacks", _top_up), "Only what already lies there."))
			if _is_home():
				row.add_child(_hint(GamePanel.small_button("Put away", _put_away), "Food into the pantry or cold chest, ingredients into a cabinet, the rest into the storeroom. Remedies stay with you."))
		else:
			row.add_child(GamePanel.small_button("Take all", func() -> void: _all(other, game.pack)))
		row.add_child(GamePanel.small_button("Sort", func() -> void:
			l.inv.sort()
			refresh()))
		l.add_child(row)
		h.add_child(l)
	card = ItemCard.new(290)
	h.add_child(card)
	refresh()


static func _hint(b: Button, t: String) -> Button:
	b.tooltip_text = t
	return b


func _is_home() -> bool:
	return other == game.shop.delivery or other in game.shop.all_stores()


func refresh() -> void:
	GamePanel.clear(_tabs)
	if _is_home():
		var all := game.shop.all_stores()
		if not game.shop.delivery.stacks.is_empty() or other == game.shop.delivery:
			all.append(game.shop.delivery)
		for i in all:
			var b := GamePanel.small_button(i.title, func() -> void:
				other = i
				refresh())
			b.disabled = i == other
			_tabs.add_child(b)
	_tabs.visible = _tabs.get_child_count() > 1
	head.text = other.title
	_mine.inv = game.pack
	_theirs.inv = other
	_theirs.bare = other == game.shop.delivery
	_mine.refresh()
	_theirs.refresh()


func _move(slot: ItemSlot, button: int, shift: bool, mine: bool) -> void:
	var from := game.pack if mine else other
	var to := other if mine else game.pack
	if slot.stack and slot.stack in from.stacks:
		var n := 1 if button == MOUSE_BUTTON_RIGHT else (ceili(slot.stack.count * 0.5) if shift else slot.stack.count)
		StackList.carry(game, {stack = slot.stack, from = from, n = n}, to, null)
		refresh()


func _all(from: Inventory, to: Inventory) -> void:
	for s: ItemStack in from.stacks.duplicate():
		from.move_to(to, s, s.count)
	game.sound(&"pickup")
	refresh()


func _top_up() -> void:
	other.top_up_from(game.pack)
	game.sound(&"pickup")
	refresh()


func _put_away() -> void:
	var n := game.shop.put_away(game.pack) + (game.shop.put_away(game.shop.delivery) if other == game.shop.delivery else 0)
	game.world.hud.toast("%d things put where they keep best." % n if n > 0 else "Nothing to put away.")
	game.sound(&"place")
	refresh()
