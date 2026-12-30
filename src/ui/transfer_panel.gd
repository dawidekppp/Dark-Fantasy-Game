class_name TransferPanel
extends GamePanel
## Moves goods between the pack and a chest, rack, crate or cart. Click = whole stack, right click = one piece.

var other: Inventory
var _mine := GamePanel.grid(5)
var _theirs := GamePanel.grid(5)
var _a := UiKit.label("", 21, UiKit.BONE)
var _b := UiKit.label("", 21, UiKit.BONE)


func fill() -> void:
	sub.text = "Click moves a stack, right click moves one"
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 26)
	body.add_child(h)
	for e: Array in [[_a, _mine, "Put everything in", func() -> void: _all(game.pack, other)], [_b, _theirs, "Take everything", func() -> void: _all(other, game.pack)]]:
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 10)
		v.add_child(e[0])
		v.add_child(GamePanel.scroll(e[1], 520, 488))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		row.add_child(GamePanel.small_button(e[2], e[3]))
		var inv: Inventory = game.pack if e[0] == _a else other
		row.add_child(GamePanel.small_button("Sort", func() -> void:
			inv.sort()
			refresh()))
		v.add_child(row)
		h.add_child(v)
	card = ItemCard.new(290)
	h.add_child(card)
	refresh()


func refresh() -> void:
	show_stacks(_mine, game.pack, _move.bind(true), 25)
	show_stacks(_theirs, other, _move.bind(false), 25)
	_a.text = "Pack   %d / %d l" % [ceili(game.pack.bulk()), game.pack.max_bulk]
	_b.text = other.title if other == game.shop.delivery else "%s   %d / %d l" % [other.title, ceili(other.bulk()), other.max_bulk]


func _move(slot: ItemSlot, button: int, _shift: bool, mine: bool) -> void:
	var from := game.pack if mine else other
	var to := other if mine else game.pack
	if slot.stack and slot.stack in from.stacks:
		if from.move_to(to, slot.stack, 1 if button == MOUSE_BUTTON_RIGHT else 9999) == 0:
			game.world.hud.toast("No room.")
		else:
			game.sound(&"pickup")
		refresh()


func _all(from: Inventory, to: Inventory) -> void:
	for s: ItemStack in from.stacks.duplicate():
		from.move_to(to, s, s.count)
	game.sound(&"pickup")
	refresh()
