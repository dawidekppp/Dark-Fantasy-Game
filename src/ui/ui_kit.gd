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
	_theme = t
	return t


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
	b.pressed.connect(action)
	return b


static func shadowed(l: Label) -> Label:
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.85))
	l.add_theme_constant_override("shadow_offset_x", 1)
	l.add_theme_constant_override("shadow_offset_y", 2)
	l.add_theme_constant_override("shadow_outline_size", 6)
	return l
