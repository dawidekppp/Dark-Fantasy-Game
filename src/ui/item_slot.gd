class_name ItemSlot
extends Control
## One square with an item: icon, count, rarity edge, quality marks, freshness bar. Emits clicks and hover, and can be
## dragged onto other slots, lists, shelves, stations or out of the window.

signal clicked(slot: ItemSlot, button: int, shift: bool)
signal dropped(data: Dictionary, onto: ItemSlot)
signal hovered(slot: ItemSlot, on: bool)

var stack: ItemStack
var empty_text := ""
var price := -1
var selected := false
var dimmed := false
var tag: Variant                      ## Whatever the owner wants to remember.
var home: Inventory                   ## Where the stack lies. Without one it cannot be dragged.
var fixture: ShelfFixture             ## Or the shelf, with `place`.
var place := -1
var _over := false
var _pressed := 0
var _font := UiKit.body_font()


func _init(s: ItemStack = null, size_px := 88.0) -> void:
	stack = s
	custom_minimum_size = Vector2(size_px, size_px)
	mouse_filter = MOUSE_FILTER_STOP
	mouse_entered.connect(func() -> void:
		_over = true
		hovered.emit(self, true)
		queue_redraw())
	mouse_exited.connect(func() -> void:
		_over = false
		hovered.emit(self, false)
		queue_redraw())


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
		accept_event()
		if e.pressed:
			_pressed = e.button_index
		elif _pressed == e.button_index:   # On release, so that a drag is not taken for a click.
			_pressed = 0
			if Rect2(Vector2.ZERO, size).has_point(e.position):
				clicked.emit(self, e.button_index, e.shift_pressed)


func _get_drag_data(_p: Vector2) -> Variant:
	if stack == null or (home == null and fixture == null):
		return null
	_pressed = 0
	var n := ceili(stack.count * 0.5) if Input.is_key_pressed(KEY_SHIFT) else stack.count
	var shown := ItemSlot.new(stack.copy(n), 76.0)
	shown.modulate.a = 0.85
	shown.mouse_filter = MOUSE_FILTER_IGNORE
	var held := Control.new()
	held.mouse_filter = MOUSE_FILTER_IGNORE
	held.add_child(shown)
	shown.position = Vector2(-38, -38)
	set_drag_preview(held)
	var d := {stack = stack, n = n, from = home}
	if fixture:
		d.fixture = fixture
		d.place = place
	return d


func _can_drop_data(_p: Vector2, d: Variant) -> bool:
	return d is Dictionary and d.has("stack") and not dropped.get_connections().is_empty()


func _drop_data(_p: Vector2, d: Variant) -> void:
	dropped.emit(d, self)


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	draw_rect(r, Color(0.075, 0.07, 0.065, 0.95) if not _over else Color(0.15, 0.125, 0.095, 0.98))
	var edge := Color(0.36, 0.31, 0.21, 0.5)
	if stack:
		edge = Color(stack.def().color(), 0.75)
	if selected or _over:
		edge = UiKit.GOLD
	draw_rect(r.grow(-0.5), edge, false, 2.0 if selected else 1.0)
	if stack == null:
		if empty_text != "":
			draw_string(_font, Vector2(4, size.y * 0.5 + 6), empty_text, HORIZONTAL_ALIGNMENT_CENTER, size.x - 8, 17, Color(UiKit.DIM, 0.6))
		return
	var icon := Items.icon(stack.id)
	var pad := size.x * 0.07
	if icon:
		draw_texture_rect(icon, Rect2(pad, pad - 2, size.x - pad * 2, size.y - pad * 2), false, Color(1, 1, 1, 0.4 if dimmed else 1.0))
	if stack.prep == &"chop":
		draw_string(_font, Vector2(6, 19), "chopped", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, UiKit.BONE)
	elif stack.prep == &"grind":
		draw_string(_font, Vector2(6, 19), "ground", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, UiKit.BONE)
	if stack.count > 1:
		_text(Vector2(0, size.y - 8), str(stack.count), 22, UiKit.BONE, HORIZONTAL_ALIGNMENT_RIGHT)
	for i in stack.tier() + 1:   # One mark per quality step.
		draw_rect(Rect2(6 + i * 7, size.y - 10, 5, 5), ItemStack.TIER_COLORS[stack.tier()])
	if stack.def().spoil_days > 0.0 and stack.fresh < 0.98:
		var h := (size.y - 24) * stack.fresh
		draw_rect(Rect2(size.x - 5, 6, 3, size.y - 24), Color(0, 0, 0, 0.5))
		draw_rect(Rect2(size.x - 5, 6 + size.y - 24 - h, 3, h), UiKit.MOSS.lerp(UiKit.BLOOD, 1.0 - stack.fresh))
	if price >= 0:
		_text(Vector2(6, 20), str(price), 19, UiKit.GOLD, HORIZONTAL_ALIGNMENT_LEFT)


func _text(p: Vector2, t: String, s: int, c: Color, align: HorizontalAlignment) -> void:
	var w := size.x - 9 - (p.x if align == HORIZONTAL_ALIGNMENT_LEFT else 0.0)
	draw_string_outline(_font, p, t, align, w, s, 6, Color(0, 0, 0, 0.85))
	draw_string(_font, p, t, align, w, s, c)
