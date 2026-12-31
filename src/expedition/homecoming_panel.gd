class_name HomecomingPanel
extends GamePanel
## After an expedition: what came home, what was met and seen, and what it opens up.

var report := {}


func fill() -> void:
	var fell: bool = report.get("fell", false)
	var worth := int(report.get("worth", 0))
	sub.text = "%s, %s" % [Regions.of(report.kind).title, Regions.DEPTHS[int(report.get("tier", 1)) - 1].to_lower()]
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 34)
	body.add_child(h)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	v.custom_minimum_size.x = 400
	h.add_child(v)
	v.add_child(ExpeditionPanel.picture(report.kind, Vector2(400, 150)))
	v.add_child(UiKit.label("You were carried home" if fell else "Home safely", 28, UiKit.BLOOD.lightened(0.35) if fell else UiKit.MOSS, true))
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 26)
	g.add_theme_constant_override("v_separation", 6)
	v.add_child(g)
	_row(g, "Brought home", "%d coins' worth" % worth, UiKit.GOLD)
	if not fell:
		var best := int(report.get("best", 0))
		_row(g, "Best from this land", "New best" if worth > best else "%d coins' worth" % best, UiKit.GOLD if worth > best else UiKit.BONE)
	_row(g, "Time in the field", ExpeditionPanel.hours_text(maxf(float(report.get("hours", 0.0)), 1.0)))
	_row(g, "Places found", "%d of %d" % [int(report.get("seen", 0)), int(report.get("seen", 0)) + int(report.get("left", 0))])
	var killed := PackedStringArray()
	for id: String in report.get("beaten", {}):
		var d: SpeciesDef = Species.all().get(StringName(id))
		if d:
			killed.append("%d x %s" % [int(report.beaten[id]), d.title.trim_prefix("The ").to_lower()])
	_row(g, "Brought down", ", ".join(killed) if not killed.is_empty() else "Nothing")
	if fell:
		StaffList._text(v, "Half of what you carried stayed out there. What was in the wagon is safe.", 400, UiKit.DIM, 19)
	for k: String in report.get("opened", []):
		v.add_child(UiKit.label("New land open: %s" % Regions.of(k).title, 21, UiKit.GOLD))
	if int(report.get("deeper", 0)) > 0:
		v.add_child(UiKit.label("You know the way to %s now" % Regions.DEPTHS[int(report.deeper) - 1].to_lower(), 21, UiKit.GOLD))
	var r := VBoxContainer.new()
	r.add_theme_constant_override("separation", 10)
	h.add_child(r)
	var goods: Array[ItemStack] = []
	for e: Dictionary in report.get("haul", []):
		goods.append(ItemStack.from_dict(e))
	goods.sort_custom(func(a: ItemStack, b: ItemStack) -> bool: return a.unit_value() * a.count > b.unit_value() * b.count)
	r.add_child(UiKit.label("The haul, best things first" if not goods.is_empty() else "Empty hands", 22))
	var grid_ := GamePanel.grid(7)
	for s in goods:
		var slot := ItemSlot.new(s)
		slot.hovered.connect(_hover)
		grid_.add_child(slot)
	for i in maxi(21 - goods.size(), 0):
		grid_.add_child(ItemSlot.new(null))
	r.add_child(GamePanel.scroll(grid_, 350, 690))
	r.add_child(UiKit.label("The wagon's load stands in the delivery crate on the porch. The rest is in your pack.", 19, UiKit.DIM))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.add_child(UiKit.button("Put it all away", _put_away, 260))
	row.add_child(UiKit.button("Done", func() -> void: ui.close(), 160))
	r.add_child(row)
	card = ItemCard.new(290)
	h.add_child(card)


func _row(g: GridContainer, a: String, b: String, color := UiKit.BONE) -> void:
	var l := UiKit.label(a, 20, UiKit.DIM)
	g.add_child(l)
	var t := UiKit.label(b, 20, color)
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	t.custom_minimum_size.x = 210
	g.add_child(t)


## Food to the larder, the rest to where more of it lies.
func _put_away() -> void:
	var n := game.shop.put_away(game.shop.delivery) + game.shop.put_away(game.pack)
	ui.close()
	game.world.hud.toast("%d pieces put away." % n if n > 0 else "There is no room left in the stores.")
