class_name NotePanel
extends GamePanel
## Something written, found out there: the text, and what it leads to.

var text := ""
var gain := ""


func fill() -> void:
	var sheet := PanelContainer.new()
	sheet.add_theme_stylebox_override("panel", UiKit.box(Color(0.60, 0.53, 0.40), Color(0.36, 0.28, 0.17), 2, 34.0))
	body.add_child(sheet)
	var l := UiKit.label(text, 24, Color(0.13, 0.09, 0.06))
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(640, 190)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	sheet.add_child(l)
	if gain != "":
		body.add_child(UiKit.label(gain, 21, UiKit.GOLD))
	body.add_child(UiKit.button("Put it back", func() -> void: ui.close(), 200))
