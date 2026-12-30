class_name WorksPanel
extends GamePanel
## The notice board of one workplace: orders in their sequence, what is missing, who works here, lease and improvements.

var place: Workplace
var _left := VBoxContainer.new()
var _right := VBoxContainer.new()


func fill() -> void:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 34)
	body.add_child(h)
	for v: VBoxContainer in [_left, _right]:
		v.add_theme_constant_override("separation", 9)
	h.add_child(GamePanel.scroll(_left, 600, 690))
	h.add_child(GamePanel.scroll(_right, 600, 410))
	refresh()


func text(parent: Control, t: String, c := UiKit.BONE, px := 20, w := 400.0) -> void:
	var l := UiKit.label(t, px, c, px >= 25)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = w
	parent.add_child(l)


static func icon(id: StringName, px := 46.0) -> TextureRect:
	var t := TextureRect.new()
	t.texture = Items.icon(id)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.custom_minimum_size = Vector2(px, px)
	return t


func refresh() -> void:
	GamePanel.clear(_left)
	GamePanel.clear(_right)
	sub.text = "Level %d   %d coins in your purse" % [place.level, game.book.money] if place.owned else "For lease   %d coins in your purse" % game.book.money
	text(_right, place.def.text, UiKit.BONE, 21)
	if place.owned:
		_orders()
		_new_orders()
		_people()
		_improve()
	else:
		_offer()


func _offer() -> void:
	text(_left, "What can be made here", UiKit.GOLD, 25, 670)
	for c in WorksData.crafts_of(place.id):
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 12)
		h.add_child(icon(c.id, 40))
		text(h, "%s   from %s%s" % [c.title(), c.parts_text(), "" if c.level == 1 else ", level %d" % c.level] if place.is_farm() == false else "%s   %s days, about %d pieces" % [c.title(), String.num(c.work, 1), c.makes], UiKit.BONE, 20, 600)
		_left.add_child(h)
	text(_right, "Daily upkeep: %d coins." % int(place.def.upkeep), UiKit.DIM)
	var b := GamePanel.small_button("Take it over for %d coins" % int(place.def.lease), func() -> void:
		if place.lease():
			game.sound(&"coins")
			game.world.hud.announce(place.def.title, "It is yours to run now")
			game.production.changed.emit()
		refresh(), 330)
	b.disabled = not place.can_lease()
	_right.add_child(b)
	if game.book.rank() < int(place.def.rank):
		text(_right, "Only for a %s." % ShopBook.RANKS[int(place.def.rank)].to_lower(), UiKit.DIM)


func _orders() -> void:
	text(_left, "Orders, first come first", UiKit.GOLD, 25, 670)
	if place.queue.is_empty():
		text(_left, "Nothing ordered. Hired hands follow this list; you can work at the bench at any time.", UiKit.DIM, 20, 670)
	for i in place.queue.size():
		var o := place.queue[i]
		var c := WorksData.craft(place.id, o.id)
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 8)
		h.add_child(icon(o.id))
		var short := place.missing(c, place.stores())
		var n := "without end" if o.left < 0 else "%d %s" % [o.left, "beds" if place.is_farm() else "rounds"]
		text(h, "%s, %s\n%s" % [c.title(), n, "Everything is there" if short.is_empty() else "Missing %s" % RecipeDef.part_text(short)], UiKit.BONE if short.is_empty() else Color(0.88, 0.52, 0.3), 19, 390)
		h.add_child(GamePanel.small_button("Up", func() -> void:
			place.move_order(i, -1)
			refresh()))
		h.add_child(GamePanel.small_button("Down", func() -> void:
			place.move_order(i, 1)
			refresh()))
		h.add_child(GamePanel.small_button("Drop", func() -> void:
			place.queue.remove_at(i)
			refresh()))
		_left.add_child(h)


func _new_orders() -> void:
	text(_left, "Add an order", UiKit.GOLD, 25, 670)
	for c in WorksData.crafts_of(place.id):
		if place.id in ["kitchen", "alchemy"] and not place.knows(c):
			continue
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 8)
		h.add_child(icon(c.id))
		var ok := place.staff_can(c)
		var about := "%s days, about %d pieces a bed" % [String.num(c.work / place.speed(), 1), c.makes] if place.is_farm() else "makes %d from %s" % [c.makes, c.parts_text()]
		text(h, "%s\n%s" % [c.title(), about if ok else ("Needs level %d" % c.level if not place.knows(c) else "Too delicate for hired hands")], UiKit.BONE if ok else UiKit.DIM, 19, 420)
		if ok:
			for n: int in [1, 5, -1]:
				h.add_child(GamePanel.small_button("+%d" % n if n > 0 else "Always", func() -> void:
					place.add_order(c.id, n)
					refresh()))
		_left.add_child(h)


func _people() -> void:
	var trade: Dictionary = WorksData.trades()[place.def.trade]
	var crew := game.production.crew_of(place.id)
	text(_right, "People  %d of %d" % [crew.size(), place.crew_size()], UiKit.GOLD, 25)
	for w in crew:
		text(_right, "%s, %s   %d a day\n%s" % [w.name, Worker.skill_name(w.skill()).to_lower(), w.wage(), StaffList.doing(w, game)])
		_right.add_child(GamePanel.small_button("Talk to %s" % w.name.get_slice(" ", 0), func() -> void: ui.open_hire(w)))
	if crew.size() < place.crew_size():
		_right.add_child(GamePanel.small_button("Look for a %s" % String(trade.title).to_lower(), func() -> void: ui.open_ledger("Staff", place.def.trade)))
	if place.id != "kitchen":
		text(_right, "Supplies %d / %d l, finished goods %d / %d l. A carrier brings what the orders need from the storeroom and takes finished goods back." % [ceili(place.input.bulk()), place.input.max_bulk, ceili(place.output.bulk()), place.output.max_bulk], UiKit.DIM, 19)
	if not place.paid:
		text(_right, "Closed today: the upkeep was not paid.", Color(0.88, 0.52, 0.3))
	text(_right, "Upkeep %d a day. Made here so far: %d." % [place.upkeep(), place.made], UiKit.DIM, 19)


func _improve() -> void:
	text(_right, "Improvement", UiKit.GOLD, 25)
	if place.level >= Workplace.LEVELS:
		text(_right, "Nothing left to improve.", UiKit.MOSS)
		return
	text(_right, place.def.levels[place.level])
	var needs := ", ".join(place.upgrade_needs().keys().map(func(k: String) -> String: return "%d x %s" % [int(place.upgrade_needs()[k]), Items.of(StringName(k)).title.to_lower()]))
	text(_right, "%d coins and %s from the storeroom or your pack." % [place.upgrade_cost(), needs], UiKit.DIM, 19)
	var why := place.upgrade_missing()
	var b := GamePanel.small_button("Improve to level %d" % (place.level + 1) if why == "" else why, func() -> void:
		if place.upgrade():
			game.sound(&"coins")
			game.world.hud.toast("%s: level %d." % [place.def.title, place.level])
		refresh(), 330)
	b.disabled = why != ""
	_right.add_child(b)
