class_name RecipePanel
extends GamePanel
## The recipe book. Unknown dishes show a hint, so there is something to try.

var _list := VBoxContainer.new()
var _page := VBoxContainer.new()
var _open: StringName


func fill() -> void:
	sub.text = "%d of %d dishes known" % [game.known.size(), Recipes.all().size()]
	body.add_child(GamePanel.small_button("Alchemy journal", func() -> void: ui.open_journal(), 220))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 30)
	body.add_child(h)
	h.add_child(GamePanel.scroll(_list, 600, 380))
	_page.custom_minimum_size = Vector2(640, 600)
	_page.add_theme_constant_override("separation", 9)
	h.add_child(_page)
	for v: String in ["pot", "grill", "pan", "oven", "bowl"]:
		_list.add_child(UiKit.label(RecipeDef.VESSEL_NAMES[v], 22, UiKit.DIM))
		for r in Recipes.for_vessel(StringName(v)):
			if String(r.vessel) != v:
				continue
			if _open == &"":
				_open = r.id
			var b := GamePanel.small_button(r.title if game.known.has(r.id) else "Unknown dish", func() -> void:
				_open = r.id
				refresh(), 350)
			b.alignment = HORIZONTAL_ALIGNMENT_LEFT
			if game.known.has(r.id):
				b.icon = Items.icon(r.id)
				b.expand_icon = true
				b.custom_minimum_size.y = 50
			_list.add_child(b)
	refresh()


func refresh() -> void:
	GamePanel.clear(_page)
	var r := Recipes.of(_open)
	var known := game.known.has(r.id)
	if known:
		var t := TextureRect.new()
		t.texture = Items.icon(r.id)
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		t.custom_minimum_size = Vector2(640, 180)
		_page.add_child(t)
	_page.add_child(UiKit.label(r.title if known else "Unknown dish", 32, UiKit.GOLD, true))
	_line(r.hint if known else "Somebody once told you: \"%s\"" % r.hint, UiKit.BONE)
	if not known:
		_line("Made in: %s." % RecipeDef.VESSEL_NAMES[String(r.vessel)].to_lower(), UiKit.DIM)
		for i: int in game.clues.get(r.id, []):
			_line("   " + RecipeDef.part_text(r.need[i]), UiKit.MOSS)
		_line("Cook it by trying, taste ingredients together at the preparation table, or find a recipe page in ruins and old camps.", UiKit.DIM)
		return
	_line("You need", UiKit.GOLD)
	for p in r.need:
		_line("   " + RecipeDef.part_text(p))
	if not r.extra.is_empty():
		_line("Better with", UiKit.GOLD)
		for p in r.extra:
			_line("   " + RecipeDef.part_text(p))
	var how := PackedStringArray([" or ".join(([String(r.vessel)] + r.also).map(func(v: String) -> String: return RecipeDef.VESSEL_NAMES[v]))])
	if r.time > 0.0:
		how.append("a low fire" if r.heat < 0.48 else ("a steady fire" if r.heat < 0.68 else "a strong fire"))
		how.append("about %d seconds over a good fire" % r.time)
	if r.stir:
		how.append("stir often")
	if r.turn:
		how.append("turn once, halfway")
	how.append("makes %d" % r.makes)
	_line(", ".join(how) + ".", UiKit.DIM)
	if game.cooked.has(r.id):
		_line("Made %d so far. Best: %s." % [game.cooked[r.id], ItemStack.TIERS[ItemStack.tier_of(game.best.get(r.id, 0.0))].to_lower()], UiKit.MOSS)


func _line(t: String, c := UiKit.BONE) -> void:
	var l := UiKit.label(t, 22, c)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 630
	_page.add_child(l)
