class_name ItemSlot
extends Control
## One square with an item: icon, count, rarity edge, quality marks, freshness bar. Emits clicks and hover.

signal clicked(slot: ItemSlot, button: int, shift: bool)
signal hovered(slot: ItemSlot, on: bool)

var stack: ItemStack
var empty_text := ""
var price := -1
var selected := false
var dimmed := false
var tag: Variant                      ## Whatever the owner wants to remember.
var _over := false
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
	if e is InputEventMouseButton and e.pressed and e.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
		clicked.emit(self, e.button_index, e.shift_pressed)
		accept_event()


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
