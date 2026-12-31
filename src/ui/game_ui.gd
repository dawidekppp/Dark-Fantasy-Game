class_name GameUi
extends CanvasLayer
## Prompts, purse, load, notices, and the windows for pack, shelves, ledger, orders, recipes and cooking.

var game: Gameplay
var panel: GamePanel
var station: Control                 ## StationView, CraftView or AlchemyView.

var _root := Control.new()
var _shade := Floor.new()
var _host := CenterContainer.new()
var _prompt := HBoxContainer.new()
var _ring := HoldRing.new()
var _coins := UiKit.shadowed(UiKit.label("", 27, UiKit.GOLD))
var _gain := UiKit.shadowed(UiKit.label("", 24, UiKit.MOSS))
var _load := UiKit.shadowed(UiKit.label("", 19, UiKit.DIM))
var _effects := UiKit.shadowed(UiKit.label("", 20, UiKit.TIDE))
var _notes := VBoxContainer.new()
var _busy := false


func _init() -> void:
	layer = 6


func setup(g: Gameplay) -> void:
	game = g
	_root.theme = UiKit.theme()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	_prompt.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_prompt.offset_top = -330
	_prompt.offset_bottom = -290
	_prompt.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_prompt.alignment = BoxContainer.ALIGNMENT_CENTER
	_prompt.add_theme_constant_override("separation", 12)
	_root.add_child(_prompt)
	_ring.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_root.add_child(_ring)
	var purse := VBoxContainer.new()
	purse.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 30)
	purse.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	purse.grow_vertical = Control.GROW_DIRECTION_BEGIN
	for l: Label in [_effects, _gain, _coins, _load]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		purse.add_child(l)
	_gain.modulate.a = 0.0
	_root.add_child(purse)
	_notes.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT, Control.PRESET_MODE_MINSIZE, 34)
	_notes.add_theme_constant_override("separation", 4)
	_root.add_child(_notes)
	_shade.color = Color(0, 0, 0, 0.45)
	_shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_shade.visible = false
	_shade.ui = self
	_root.add_child(_shade)
	_host.set_anchors_preset(Control.PRESET_FULL_RECT)
	_host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_host)
	game.pack_changed.connect(_update_purse)
	game.book.changed.connect(_update_purse)
	_update_purse()


func is_busy() -> bool:
	return panel != null or station != null


func _update_purse() -> void:
	_coins.text = "%d coins" % game.book.money
	var w := game.pack.weight()
	_load.text = "Pack %d / %d l   %s kg" % [ceili(game.pack.bulk()), game.pack.max_bulk, String.num(w, 1)]
	if game.hands:
		_load.text += "\nCarrying: %s   %s puts it down" % [game.hands.def().title, Settings.key_name("drop")]
	_load.add_theme_color_override("font_color", UiKit.DIM if w <= Gameplay.EASY_LOAD[game._pack_level()] else Color(0.88, 0.52, 0.3))


func _process(_delta: float) -> void:
	if game and Engine.get_process_frames() % 15 == 0:
		_effects.text = "\n".join(game.tonics.lines())


func show_prompt(main: String, alt: String) -> void:
	GamePanel.clear(_prompt)
	for e: Array in [[Settings.key_name("interact"), main], [Settings.key_name("interact_alt"), alt]]:
		if e[1] == "":
			continue
		var key := PanelContainer.new()
		key.add_theme_stylebox_override("panel", UiKit.box(Color(0.06, 0.055, 0.05, 0.9), UiKit.GOLD, 1, 5.0))
		var k := UiKit.label(e[0], 21, UiKit.GOLD, true)
		k.custom_minimum_size.x = 22
		k.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		key.add_child(k)
		_prompt.add_child(key)
		_prompt.add_child(UiKit.shadowed(UiKit.label(e[1], 24, UiKit.BONE)))


func show_hold(f: float) -> void:
	_ring.value = f
	_ring.queue_redraw()


## Small line on the left: something was picked up or stored.
func notice(text: String, item: StringName = &"") -> void:
	var h := HBoxContainer.new()
	if item != &"":
		var t := TextureRect.new()
		t.texture = Items.icon(item)
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.custom_minimum_size = Vector2(44, 44)
		h.add_child(t)
	h.add_child(UiKit.shadowed(UiKit.label(text, 22, UiKit.BONE)))
	_notes.add_child(h)
	if _notes.get_child_count() > 6:
		_notes.get_child(0).queue_free()
	var tw := h.create_tween()
	tw.tween_interval(2.6)
	tw.tween_property(h, "modulate:a", 0.0, 0.6)
	tw.tween_callback(h.queue_free)


func sale(coins: int) -> void:
	_gain.text = "+%d" % coins
	_gain.modulate.a = 1.0
	create_tween().tween_property(_gain, "modulate:a", 0.0, 1.8).set_delay(0.8)
	refresh()


func refresh() -> void:
	if panel and not _busy:   # A window may change goods while it redraws itself.
		_busy = true
		panel.refresh()
		_busy = false


# ---------------------------------------------------------------- windows

func _open(p: GamePanel, title: String, subtitle := "") -> void:
	close()
	panel = p
	_host.add_child(p)
	_busy = true
	p.build(self, title, subtitle)
	_busy = false
	_shade.visible = true
	_take_mouse(true)
	_swish()


## Windows come up softly with the sound of paper.
func _swish() -> void:
	var p := panel
	p.modulate.a = 0.0
	p.create_tween().tween_property(p, "modulate:a", 1.0, 0.12)
	if not game._sounds.has(&"ui_open"):
		game._sounds[&"ui_open"] = load("res://assets/audio/ui_open.wav")
	game.sound(&"ui_open", Vector3.INF, -6.0)


func _take_mouse(on: bool) -> void:
	game.world.player.controls_enabled = not on
	_prompt.visible = not on
	if not OS.get_cmdline_user_args().has("--no-capture"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if on else Input.MOUSE_MODE_CAPTURED


func close() -> void:
	if panel:
		panel.queue_free()
		panel = null
	if station:
		station.leave()
		station = null
	_shade.visible = false
	_take_mouse(false)


func open_pack() -> void:
	_open(PackPanel.new(), "Pack")


func open_transfer(inv: Inventory) -> void:
	var p := TransferPanel.new()
	p.other = inv
	_open(p, inv.title)


func open_shelf(f: ShelfFixture) -> void:
	var p := ShelfPanel.new()
	p.fixture = f
	_open(p, f.title)


func open_ledger(page := "Overview", trade := "") -> void:
	var p := LedgerPanel.new()
	p.page = page
	p.trade = trade
	_open(p, "Shop ledger")


func open_works(id: String) -> void:
	var p := WorksPanel.new()
	p.place = game.production.works[id]
	_open(p, p.place.def.title)


func open_hire(w: Worker) -> void:
	var p := HirePanel.new()
	p.worker = w
	_open(p, w.name)


func open_journal() -> void:
	_open(JournalPanel.new(), "Alchemy journal")


func open_craft(id: String) -> void:
	close()
	var v := CraftView.new()
	station = v
	_root.add_child(v)
	v.enter(self, id)
	_take_mouse(true)


func open_lab() -> void:
	close()
	var v := AlchemyView.new()
	station = v
	_root.add_child(v)
	v.enter(self)
	_take_mouse(true)


## The expedition screen, reached at the WYRUSZ signpost.
func open_homecoming(report: Dictionary) -> void:
	var p := HomecomingPanel.new()
	p.report = report
	_open(p, String(report.get("place", "Home again")))


func open_expeditions(kind := "temperate") -> void:
	var p := ExpeditionPanel.new()
	p.kind = kind
	_open(p, "Expeditions")


func open_build() -> void:
	close()
	var v := BuildView.new()
	station = v
	_root.add_child(v)
	v.enter(self)
	_take_mouse(true)


## Planning: the inside while the player stands in the shop, the land everywhere else.
func open_plans() -> void:
	if game.shop.is_inside(game.world.player.global_position):
		open_furnish()
	else:
		open_build()


func open_furnish() -> void:
	close()
	var v := FurnishView.new()
	station = v
	_root.add_child(v)
	v.enter(self)
	_take_mouse(true)


func open_orders() -> void:
	open_board("Orders")


func open_board(page := "Contracts") -> void:
	var p := BoardPanel.new()
	p.page = page
	_open(p, "Notice board")


func open_trade(o: Outpost, trader: Villager) -> void:
	var p := TradePanel.new()
	p.outpost = o
	p.trader = trader
	_open(p, trader.person_name)


func open_chronicle(page := "Goals") -> void:
	var p := ChroniclePanel.new()
	p.page = page
	_open(p, "Journal")


func open_recipes() -> void:
	_open(RecipePanel.new(), "Recipe book")


func open_station(kind: String) -> void:
	close()
	var v := StationView.new()
	station = v
	_root.add_child(v)
	v.enter(self, kind)
	_take_mouse(true)


## The preparation table: lay out ingredients, see what could come of them, try new things.
func open_prep() -> void:
	_open(PrepPanel.new(), "Preparation table")


func _input(event: InputEvent) -> void:
	if not is_busy() or event.is_echo() or not event is InputEventKey:
		return
	if get_viewport().gui_get_focus_owner() is LineEdit:   # Typing in a search field.
		if event.is_action_pressed("pause"):
			get_viewport().gui_release_focus()
			get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("pause") or (event.is_action_pressed("inventory") and panel) or (event.is_action_pressed("recipes") and panel) or (event.is_action_pressed("journal") and panel) or (event.is_action_pressed("interact") and not (station and station.keeps_key(event))):
		close()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("map"):
		get_viewport().set_input_as_handled()


class Floor extends ColorRect:
	## Everything outside the window. Goods dragged here are put on the ground.
	var ui: GameUi

	func _can_drop_data(_p: Vector2, d: Variant) -> bool:
		return d is Dictionary and d.get("from") is Inventory

	func _drop_data(_p: Vector2, d: Variant) -> void:
		var from: Inventory = d.from
		if d.stack in from.stacks:
			var g := ui.game
			g.drop_stack(from.take(d.stack, int(d.n)), g.world.player.global_position + Basis(Vector3.UP, g.world.player.facing()) * Vector3(0, 0, 0.9))
			g.sound(&"place")
			ui.refresh()


class HoldRing extends Control:
	var value := 0.0

	func _init() -> void:
		mouse_filter = MOUSE_FILTER_IGNORE

	func _draw() -> void:
		if value > 0.0:
			draw_arc(Vector2(0, 90), 24, 0, TAU, 40, Color(0, 0, 0, 0.5), 7.0, true)
			draw_arc(Vector2(0, 90), 24, -PI / 2, -PI / 2 + TAU * value, 40, UiKit.GOLD, 5.0, true)
