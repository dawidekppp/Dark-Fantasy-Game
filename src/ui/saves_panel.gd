class_name SavesPanel
extends PanelContainer
## All save slots with picture, day and playtime. Used to load from both menus and to save from the pause menu.

signal closed
signal save_chosen(slot: int)
signal load_chosen(slot: int)

var can_save := false
var _list := VBoxContainer.new()
var _sure := -1                    ## Slot that asks "sure?" and for what.
var _what := ""


func _init(saving := false) -> void:
	can_save = saving
	theme = UiKit.theme()
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	add_child(v)
	v.add_child(UiKit.label("Save and load" if saving else "Load world", 32, UiKit.GOLD, true))
	_list.add_theme_constant_override("separation", 10)
	v.add_child(GamePanel.scroll(_list, 590, 860))
	v.add_child(UiKit.button("Back", func() -> void: closed.emit(), 220))
	fill()


func fill() -> void:
	GamePanel.clear(_list)
	for s in SaveManager.SLOTS:
		var d := SaveManager.read(s)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 16)
		_list.add_child(row)
		row.add_child(_picture(s, d.is_empty()))
		var v := VBoxContainer.new()
		v.custom_minimum_size.x = 370
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_child(v)
		if d.is_empty():
			v.add_child(UiKit.label("%d.  Empty" % (s + 1), 23, UiKit.DIM))
		else:
			var mins := int(d.get("playtime", 0.0)) / 60
			var book: Dictionary = d.get("carried", d.get("gameplay", {})).get("book", {})
			v.add_child(UiKit.label("%d.  Day %d%s" % [s + 1, int(d.get("day", 1)), "   this game" if can_save and s == Session.slot else ""], 24, UiKit.GOLD, true))
			v.add_child(UiKit.label("%d coins, %dh %02dm played, seed %d" % [int(book.get("money", 0)), mins / 60, mins % 60, int(d.seed)], 20))
			v.add_child(UiKit.label("Saved %s" % d.get("saved_at", ""), 18, UiKit.DIM))
		var b := VBoxContainer.new()
		b.add_theme_constant_override("separation", 6)
		row.add_child(b)
		if can_save:
			b.add_child(_ask(s, "Save here", not d.is_empty() and s != Session.slot, func() -> void: save_chosen.emit(s)))
		if not d.is_empty():
			b.add_child(_ask(s, "Load", can_save, func() -> void: load_chosen.emit(s)))
			if not (can_save and s == Session.slot):
				b.add_child(_ask(s, "Delete", true, func() -> void: SaveManager.erase(s)))


## Buttons that lose something ask once more.
func _ask(slot: int, text: String, careful: bool, does: Callable) -> Button:
	var asking := _sure == slot and _what == text
	var b := GamePanel.small_button({"Save here": "Overwrite?", "Load": "Leave this game?", "Delete": "Really delete?"}[text] if asking else text, func() -> void:
		if careful and not asking:
			_sure = slot
			_what = text
		else:
			_sure = -1
			does.call()
		fill.call_deferred(), 190)
	return b


func _picture(slot: int, empty: bool) -> Control:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UiKit.box(Color(0.02, 0.02, 0.02, 0.8), Color(0.42, 0.35, 0.22, 0.5), 1, 2.0))
	p.custom_minimum_size = Vector2(196, 112)
	var img := null if empty else SaveManager.picture(slot)
	if img:
		var t := TextureRect.new()
		t.texture = ImageTexture.create_from_image(img)
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		p.add_child(t)
	return p
