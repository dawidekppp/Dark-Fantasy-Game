class_name UiKit
extends RefCounted
## Shared look of the interface: fonts, colours, theme and small widget helpers.

const GOLD := Color(0.80, 0.68, 0.44)
const BONE := Color(0.86, 0.83, 0.76)
const DIM := Color(0.60, 0.57, 0.51)
const PANEL := Color(0.045, 0.043, 0.042, 0.94)
const BLOOD := Color(0.55, 0.13, 0.11)
const MOSS := Color(0.44, 0.53, 0.30)
const TIDE := Color(0.36, 0.55, 0.63)

static var _theme: Theme


static func title_font(weight := 600) -> Font:
	var f := FontVariation.new()
	f.base_font = load("res://assets/fonts/Cinzel.ttf")
	f.variation_opentype = {"wght": weight}
	f.spacing_glyph = 2
	return f


static func body_font() -> Font:
	var f := FontVariation.new()
	f.base_font = load("res://assets/fonts/EBGaramond.ttf")
	f.variation_opentype = {"wght": 480}
	return f


static func box(bg: Color, border := Color.TRANSPARENT, width := 0, pad := 12.0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(width)
	s.set_corner_radius_all(2)
	s.set_content_margin_all(pad)
	return s


static func theme() -> Theme:
	if _theme:
		return _theme
	var t := Theme.new()
	t.default_font = body_font()
	t.default_font_size = 21
	t.set_color("font_color", "Label", BONE)
	t.set_stylebox("panel", "PanelContainer", box(PANEL, Color(0.42, 0.35, 0.22, 0.65), 1, 26.0))
	for c: String in ["Button", "OptionButton"]:
		t.set_stylebox("normal", c, box(Color(0.10, 0.095, 0.088, 0.9), Color(0.36, 0.31, 0.21, 0.55), 1, 11.0))
		t.set_stylebox("hover", c, box(Color(0.19, 0.16, 0.12, 0.96), GOLD, 1, 11.0))
		t.set_stylebox("pressed", c, box(Color(0.26, 0.20, 0.13, 1.0), GOLD, 1, 11.0))
		t.set_stylebox("focus", c, box(Color.TRANSPARENT, GOLD, 1, 11.0))
		t.set_stylebox("disabled", c, box(Color(0.07, 0.07, 0.07, 0.7), Color(0.2, 0.2, 0.2, 0.4), 1, 11.0))
		t.set_color("font_color", c, BONE)
		t.set_color("font_hover_color", c, Color(1.0, 0.93, 0.78))
		t.set_color("font_disabled_color", c, Color(0.42, 0.41, 0.39))
	t.set_stylebox("normal", "LineEdit", box(Color(0.03, 0.03, 0.03, 0.95), Color(0.42, 0.35, 0.22, 0.7), 1, 10.0))
	t.set_stylebox("focus", "LineEdit", box(Color(0.03, 0.03, 0.03, 0.0), GOLD, 1, 10.0))
	t.set_color("font_color", "LineEdit", BONE)
	t.set_color("font_placeholder_color", "LineEdit", DIM)
	t.set_stylebox("slider", "HSlider", box(Color(0.2, 0.18, 0.15), Color.TRANSPARENT, 0, 3.0))
	t.set_stylebox("grabber_area", "HSlider", box(Color(0.55, 0.45, 0.28), Color.TRANSPARENT, 0, 3.0))
	t.set_stylebox("grabber_area_highlight", "HSlider", box(GOLD, Color.TRANSPARENT, 0, 3.0))
	t.set_stylebox("panel", "PopupMenu", box(Color(0.06, 0.055, 0.05), Color(0.42, 0.35, 0.22, 0.65), 1, 8.0))
	# Everything Godot would otherwise draw in its own grey style.
	for c: String in ["VScrollBar", "HScrollBar"]:
		t.set_stylebox("scroll", c, box(Color(0.02, 0.02, 0.02, 0.6), Color(0.42, 0.35, 0.22, 0.25), 1, 3.0))
		t.set_stylebox("grabber", c, box(Color(0.42, 0.35, 0.22, 0.75), Color.TRANSPARENT, 0, 4.0))
		t.set_stylebox("grabber_highlight", c, box(Color(0.62, 0.52, 0.32, 0.95), Color.TRANSPARENT, 0, 4.0))
		t.set_stylebox("grabber_pressed", c, box(GOLD, Color.TRANSPARENT, 0, 4.0))
	var none := StyleBoxEmpty.new()
	for c: String in ["CheckButton", "CheckBox"]:
		for state: String in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
			t.set_stylebox(state, c, none)
		t.set_stylebox("focus", c, box(Color.TRANSPARENT, Color(GOLD, 0.6), 1, 4.0))
	t.set_icon("checked", "CheckButton", _switch(true))
	t.set_icon("unchecked", "CheckButton", _switch(false))
	for k: String in ["checked", "unchecked"]:
		t.set_icon(k, "CheckBox", _switch(k == "checked"))
	t.set_icon("arrow", "OptionButton", _shape(16, 16, func(x: float, y: float) -> float: return 1.0 if y > 0.25 and y < 0.75 and absf(x - 0.5) < (0.75 - y) * 0.9 else 0.0, GOLD))
	for g: String in ["grabber", "grabber_highlight"]:
		t.set_icon(g, "HSlider", _shape(18, 18, func(x: float, y: float) -> float: return clampf((0.48 - absf(x - 0.5) - absf(y - 0.5)) * 12.0, 0.0, 1.0), GOLD if g == "grabber" else Color(1.0, 0.9, 0.65)))
	t.set_stylebox("hover", "PopupMenu", box(Color(0.22, 0.17, 0.11), Color.TRANSPARENT, 0, 6.0))
	t.set_stylebox("separator", "PopupMenu", none)
	t.set_color("font_color", "PopupMenu", BONE)
	t.set_color("font_hover_color", "PopupMenu", Color(1.0, 0.93, 0.78))
	t.set_constant("v_separation", "PopupMenu", 8)
	for k: String in ["radio_checked", "radio_unchecked", "checked", "unchecked"]:
		t.set_icon(k, "PopupMenu", _shape(14, 14, func(x: float, y: float) -> float: return clampf((0.42 - absf(x - 0.5) - absf(y - 0.5)) * 10.0, 0.0, 1.0), GOLD if not k.contains("un") else Color(0.3, 0.27, 0.2)))
	t.set_stylebox("panel", "TooltipPanel", box(Color(0.05, 0.046, 0.042, 0.97), Color(0.55, 0.46, 0.28, 0.8), 1, 10.0))
	t.set_color("font_color", "TooltipLabel", BONE)
	t.set_font_size("font_size", "TooltipLabel", 19)
	_theme = t
	return t


static func _shape(w: int, h: int, f: Callable, color: Color) -> ImageTexture:
	var img := Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	for y in h:
		for x in w:
			img.set_pixel(x, y, Color(color, color.a * f.call((x + 0.5) / w, (y + 0.5) / h)))
	return ImageTexture.create_from_image(img)


## A small wooden latch: left and dark when off, right and gold when on.
static func _switch(on: bool) -> ImageTexture:
	var img := Image.create_empty(52, 24, false, Image.FORMAT_RGBA8)
	for y in 24:
		for x in 52:
			var edge := x == 0 or y == 0 or x == 51 or y == 23
			var c := Color(0.55, 0.46, 0.28, 0.9) if edge else (Color(0.24, 0.19, 0.11) if on else Color(0.05, 0.05, 0.05))
			var left := 27 if on else 4
			if x >= left and x < left + 21 and y > 3 and y < 20:
				c = GOLD if on else Color(0.36, 0.33, 0.28)
				if (x - left) % 7 == 3:
					c = c.darkened(0.35)
			img.set_pixel(x, y, c)
	return ImageTexture.create_from_image(img)


static func label(text: String, size := 21, color := BONE, title := false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if title:
		l.add_theme_font_override("font", title_font())
	return l


static func button(text: String, action: Callable, width := 340.0) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(width, 50)
	if action.is_valid():
		b.pressed.connect(action)
	return b


## Gold angles in the four corners of a panel.
static func corners(c: Control) -> void:
	var m := 7.0
	for s: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 1)]:
		var p := Vector2(lerpf(m, c.size.x - m, s.x), lerpf(m, c.size.y - m, s.y))
		var d := Vector2(1.0 - 2.0 * s.x, 1.0 - 2.0 * s.y)
		c.draw_polyline(PackedVector2Array([p + Vector2(26 * d.x, 0), p, p + Vector2(0, 26 * d.y)]), Color(GOLD, 0.75), 2.0)
		c.draw_rect(Rect2(p + d * 6.0 - Vector2(2, 2), Vector2(4, 4)), Color(GOLD, 0.6))


static func shadowed(l: Label) -> Label:
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.85))
	l.add_theme_constant_override("shadow_offset_x", 1)
	l.add_theme_constant_override("shadow_offset_y", 2)
	l.add_theme_constant_override("shadow_outline_size", 6)
	return l
