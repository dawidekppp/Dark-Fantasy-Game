class_name StackList
extends VBoxContainer
## The contents of one inventory in a window: how full it is, filters by kind, a search field and slots that can be
## clicked or dragged. Used by every window that shows goods.

signal picked(slot: ItemSlot, button: int, shift: bool)
signal dropped(data: Dictionary, onto: ItemSlot)

const GROUPS := {
	"All": [],
	"Food": [&"food"],
	"Ingredients": [&"ingredient", &"plant"],
	"Materials": [&"material", &"mineral", &"animal"],
	"Remedies": [&"medicine"],
	"Wares": [&"trade", &"tool"],
	"Rare": [&"monster", &"artifact"],
}

var inv: Inventory
var name_shown := ""
var filter := "All"
var words := ""
var keep := Callable()             ## Only stacks this accepts are shown.
var min_slots := 25
var selected: ItemStack
var panel: GamePanel
var bare := false                  ## No filled bar, for places without a limit.
var _head := UiKit.label("", 21, UiKit.BONE)
var _bar: ProgressBar
var _chips := HBoxContainer.new()
var _grid: GridContainer


func _init(owner_panel: GamePanel, columns: int, height: float, search := false) -> void:
	panel = owner_panel
	add_theme_constant_override("separation", 8)
	var top := HBoxContainer.new()
	add_child(top)
	_head.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(_head)
	if search:
		var find := LineEdit.new()
		find.placeholder_text = "Search"
		find.clear_button_enabled = true
		find.custom_minimum_size = Vector2(170, 34)
		find.add_theme_font_size_override("font_size", 18)
		find.text_changed.connect(func(t: String) -> void:
			words = t.to_lower()
			refresh())
		top.add_child(find)
	_bar = GamePanel.bar(0.0, UiKit.MOSS, 0, 7)
	_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_child(_bar)
	_chips.add_theme_constant_override("separation", 4)
	add_child(_chips)
	_grid = GamePanel.grid(columns)
	var s := GamePanel.scroll(_grid, height, columns * 94 + 18)
	s.set_drag_forwarding(Callable(), func(_p: Vector2, d: Variant) -> bool: return d is Dictionary and d.has("stack"), func(_p: Vector2, d: Variant) -> void: dropped.emit(d, null))
	_grid.set_drag_forwarding(Callable(), func(_p: Vector2, d: Variant) -> bool: return d is Dictionary and d.has("stack"), func(_p: Vector2, d: Variant) -> void: dropped.emit(d, null))
	add_child(s)


func shows(s: ItemStack) -> bool:
	if keep.is_valid() and not keep.call(s):
		return false
	if words != "" and not s.def().title.to_lower().contains(words):
		return false
	return filter == "All" or s.def().category in GROUPS[filter]


func refresh() -> void:
	if inv == null:
		return
	var full := inv.bulk() / maxf(inv.max_bulk, 1.0)
	_head.text = name_shown if name_shown != "" else inv.title
	if not bare:
		_head.text += "   %d / %d l" % [ceili(inv.bulk()), inv.max_bulk]
	_bar.visible = not bare
	_bar.value = full
	_bar.add_theme_stylebox_override("fill", UiKit.box(UiKit.MOSS if full < 0.8 else (UiKit.GOLD if full < 0.97 else UiKit.BLOOD), Color.TRANSPARENT, 0, 0))
	if filter != "All" and not inv.stacks.any(func(s: ItemStack) -> bool: return s.def().category in GROUPS[filter]):
		filter = "All"
	GamePanel.clear(_chips)
	for g: String in GROUPS:
		var n := inv.stacks.filter(func(s: ItemStack) -> bool: return (not keep.is_valid() or keep.call(s)) and (g == "All" or s.def().category in GROUPS[g])).size()
		if n == 0 and g != "All":
			continue
		var b := GamePanel.small_button(g, func() -> void:
			filter = g
			refresh())
		b.custom_minimum_size.y = 28
		b.add_theme_font_size_override("font_size", 16)
		b.disabled = filter == g
		_chips.add_child(b)
	GamePanel.clear(_grid)
	var shown := 0
	for s in inv.stacks:
		if shows(s):
			var sl := ItemSlot.new(s)
			sl.home = inv
			sl.selected = s == selected
			sl.clicked.connect(func(x: ItemSlot, b: int, sh: bool) -> void: picked.emit(x, b, sh))
			sl.hovered.connect(panel._hover)
			sl.dropped.connect(func(d: Dictionary, onto: ItemSlot) -> void: dropped.emit(d, onto))
			_grid.add_child(sl)
			shown += 1
	while shown < min_slots or shown % _grid.columns != 0:
		var e := ItemSlot.new(null)
		e.home = inv
		e.dropped.connect(func(d: Dictionary, onto: ItemSlot) -> void: dropped.emit(d, onto))
		_grid.add_child(e)
		shown += 1


func slots() -> Array[Node]:
	return _grid.get_children()


## What a drop on this list means: sorting by hand inside, or a move from the other side. Returns pieces moved.
static func carry(game: Gameplay, d: Dictionary, to: Inventory, onto: ItemSlot) -> int:
	var s: ItemStack = d.stack
	if d.has("fixture"):   # From a shelf place.
		var f: ShelfFixture = d.fixture
		var back := f.take(int(d.place), s.count)
		var n := to.add(back)
		if back.count > 0:
			f.put(int(d.place), back)
		_say(game, n, to, s)
		return n
	var from: Inventory = d.from
	if from == null or s not in from.stacks:
		return 0
	if from == to:
		from.arrange(s, onto.stack if onto else null)
		return 0
	var n := from.move_to(to, s, int(d.get("n", s.count)))
	_say(game, n, to, s)
	return n


static func _say(game: Gameplay, n: int, to: Inventory, s: ItemStack) -> void:
	if n > 0:
		game.sound(&"pickup")
	elif to.keeps != "" and not to.takes(s.id):
		game.world.hud.toast(Inventory.WANTS[to.keeps] + ".")
	else:
		game.world.hud.toast("No room.")
