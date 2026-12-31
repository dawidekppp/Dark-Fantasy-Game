class_name GamePanel
extends PanelContainer
## Base of the in-game windows: title, close hint, a body to fill, and helpers for item grids and the item card.

var ui: GameUi
var game: Gameplay
var head := UiKit.label("", 34, UiKit.GOLD, true)
var sub := UiKit.label("", 20, UiKit.DIM)
var body := VBoxContainer.new()
var card: ItemCard


func build(u: GameUi, title: String, subtitle := "") -> void:
	ui = u
	game = u.game
	head.text = title
	sub.text = subtitle
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	add_child(v)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 22)
	v.add_child(top)
	top.add_child(head)
	sub.size_flags_vertical = Control.SIZE_SHRINK_END
	top.add_child(sub)
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(gap)
	top.add_child(small_button("Close  Esc", func() -> void: ui.close()))
	var line := ColorRect.new()
	line.color = Color(0.55, 0.46, 0.28, 0.5)
	line.custom_minimum_size.y = 1
	v.add_child(line)
	body.add_theme_constant_override("separation", 12)
	v.add_child(body)
	fill()
	_tabs_between_books(top)


## The player's own books are one key press apart.
func _tabs_between_books(top: HBoxContainer) -> void:
	var books := {PackPanel = ["Pack", ui.open_pack], ChroniclePanel = ["Journal", ui.open_chronicle], RecipePanel = ["Recipes", ui.open_recipes], JournalPanel = ["Alchemy", ui.open_journal]}
	var me: String = get_script().get_global_name()
	if not books.has(me):
		return
	var at := 2
	for k: String in books:
		if k != me:
			var b := small_button(books[k][0], books[k][1])
			b.modulate = Color(0.85, 0.85, 0.85)
			top.add_child(b)
			top.move_child(b, at + 1)
			at += 1


## Small gold corners, so a window looks made rather than drawn by the engine.
func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAW:
		UiKit.corners(self)


## Overridden by each window. Called again by refresh().
func fill() -> void:
	pass


func refresh() -> void:
	pass


static func small_button(text: String, action: Callable, width := 0.0) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(width, 38)
	b.add_theme_font_size_override("font_size", 19)
	b.focus_mode = Control.FOCUS_NONE
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if action.is_valid():
		b.pressed.connect(action)
	return b


static func clear(n: Node) -> void:
	for c in n.get_children():
		n.remove_child(c)
		c.queue_free()


static func scroll(content: Control, h: float, w := 0.0) -> ScrollContainer:
	var s := ScrollContainer.new()
	s.custom_minimum_size = Vector2(w, h)
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.add_child(content)
	return s


static func grid(columns: int) -> GridContainer:
	var g := GridContainer.new()
	g.columns = columns
	g.add_theme_constant_override("h_separation", 6)
	g.add_theme_constant_override("v_separation", 6)
	return g


## Fills a grid with slots for an inventory. `keep` may filter stacks.
func show_stacks(g: GridContainer, inv: Inventory, on_click: Callable, min_slots := 0, keep := Callable()) -> void:
	clear(g)
	var n := 0
	for s in inv.stacks:
		if keep.is_valid() and not keep.call(s):
			continue
		var sl := ItemSlot.new(s)
		sl.clicked.connect(on_click)
		sl.hovered.connect(_hover)
		g.add_child(sl)
		n += 1
	while n < min_slots:
		g.add_child(ItemSlot.new(null))
		n += 1


func _hover(slot: ItemSlot, on: bool) -> void:
	if card and on and slot.stack:
		card.show_stack(slot.stack, game)


static func bar(value: float, color: Color, w: float, h := 12.0) -> ProgressBar:
	var p := ProgressBar.new()
	p.show_percentage = false
	p.max_value = 1.0
	p.step = 0.001
	p.value = value
	p.custom_minimum_size = Vector2(w, h)
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.add_theme_stylebox_override("background", UiKit.box(Color(0.02, 0.02, 0.02, 0.7), Color(0.5, 0.43, 0.3, 0.5), 1, 0))
	p.add_theme_stylebox_override("fill", UiKit.box(color, Color.TRANSPARENT, 0, 0))
	return p


class ItemCard extends VBoxContainer:
	## Everything worth knowing about one stack.
	var _icon := TextureRect.new()
	var _title := UiKit.label("", 27, UiKit.GOLD, true)
	var _kind := UiKit.label("", 19)
	var _text := UiKit.label("", 21, UiKit.BONE)
	var _facts := UiKit.label("", 20, UiKit.DIM)

	func _init(width := 330.0) -> void:
		custom_minimum_size = Vector2(width, 500)
		add_theme_constant_override("separation", 8)
		_icon.custom_minimum_size = Vector2(width, 170)
		_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		for l: Label in [_title, _text, _facts]:
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			l.custom_minimum_size.x = width
		for c: Control in [_icon, _title, _kind, _text, _facts]:
			add_child(c)
		_text.text = "Point at something to read about it."

	func show_stack(s: ItemStack, game: Gameplay) -> void:
		var d := s.def()
		_icon.texture = Items.icon(s.id)
		_title.text = s.title()
		_kind.text = "%s, %s" % [ItemDef.RARITY_NAMES[d.rarity], ItemDef.CATEGORY_NAMES.get(String(d.category), "Item").to_lower()]
		_kind.add_theme_color_override("font_color", d.color())
		_text.text = d.description
		var f := PackedStringArray()
		f.append("Quality: %s" % ItemStack.TIERS[s.tier()])
		if d.spoil_days > 0.0:
			f.append("%s. %s" % [s.fresh_name(), d.storage_note()])
		else:
			f.append(d.storage_note())
		if Arms.note(s.id) != "":
			f.append(Arms.note(s.id))
		f.append("Weight %s kg, space %s l each" % [String.num(d.weight, 2), String.num(d.bulk, 2)])
		if d.sellable and s.prep == &"":
			f.append("Worth about %d coins, your price %d" % [roundi(s.unit_value()), game.book.asking(s)])
		var r := Recipes.of(s.id)
		if r and game.known.has(r.id):
			f.append("Made from %s" % ", ".join(r.need.map(RecipeDef.part_text)))
		elif Tonics.does(s.id) != "":
			f.append(Tonics.does(s.id))
		elif Gear.DOES.has(s.id):
			f.append(Gear.DOES[s.id])
		elif not d.prep.is_empty():
			f.append("Can be " + " or ".join(d.prep.map(func(p: StringName) -> String: return "chopped" if p == &"chop" else "ground")))
		if game.alchemy.lore.has(s.id):
			f.append("In the flask: %s" % Alchemy.describe(Alchemy.reagents()[s.id]))
		_facts.text = "\n".join(f)
