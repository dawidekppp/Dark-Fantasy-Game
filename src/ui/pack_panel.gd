class_name PackPanel
extends GamePanel
## The pack: what is in it, how heavy it is, and what can be done with each thing.

var _list: StackList
var _actions := HBoxContainer.new()
var _load := UiKit.label("", 20, UiKit.DIM)
var _picked: ItemStack


func fill() -> void:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 26)
	body.add_child(h)
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 10)
	h.add_child(left)
	sub.text = "Drag to sort, or out of the window to drop"
	_list = StackList.new(self, 8, 500, true)
	_list.inv = game.pack
	_list.min_slots = 32
	_list.picked.connect(_on_click)
	_list.dropped.connect(func(d: Dictionary, onto: ItemSlot) -> void:
		StackList.carry(game, d, game.pack, onto)
		refresh())
	left.add_child(_list)
	left.add_child(_load)
	card = ItemCard.new()
	var right := VBoxContainer.new()
	h.add_child(right)
	right.add_child(card)
	_actions.add_theme_constant_override("separation", 8)
	right.add_child(_actions)
	refresh()


func refresh() -> void:
	_list.refresh()
	_mark()
	var easy: float = Gameplay.EASY_LOAD[game._pack_level()]
	var w := game.pack.weight()
	_load.text = "Space %d of %d litres. Weight %s kg%s" % [ceili(game.pack.bulk()), game.pack.max_bulk, String.num(w, 1), "" if w <= easy else ", over %d kg slows you down" % easy]
	_load.add_theme_color_override("font_color", UiKit.DIM if w <= easy else Color(0.85, 0.5, 0.3))


func _on_click(slot: ItemSlot, _b: int, _s: bool) -> void:
	_picked = slot.stack
	_mark()


func _mark() -> void:
	if _picked not in game.pack.stacks:
		_picked = null
	for c: ItemSlot in _list.slots():
		c.selected = c.stack != null and c.stack == _picked
		c.queue_redraw()
	GamePanel.clear(_actions)
	if _picked == null:
		return
	card.show_stack(_picked, game)
	var use := game.can_use(_picked)
	if use != "":
		_actions.add_child(GamePanel.small_button(use, func() -> void:
			game.use_item(_picked)
			refresh()))
	_actions.add_child(GamePanel.small_button("Drop one", _drop.bind(1)))
	if _picked.count > 1:
		_actions.add_child(GamePanel.small_button("Split", func() -> void:
			game.pack.split(_picked)
			refresh()))
		_actions.add_child(GamePanel.small_button("Drop all", _drop.bind(_picked.count)))


func _drop(n: int) -> void:
	if _picked:
		game.drop_stack(game.pack.take(_picked, n), game.world.player.global_position + Basis(Vector3.UP, game.world.player.facing()) * Vector3(0, 0, 0.9))
		refresh()
