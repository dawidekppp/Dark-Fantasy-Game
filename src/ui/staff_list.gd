class_name StaffList
extends RefCounted
## The pages "Works" and "Staff" of the shop ledger.

static func doing(w: Worker, game: Gameplay) -> String:
	var plan := w.plan_at(game.world.env.hour)
	if plan != "work":
		return {sleep = "Asleep", meal = "Eating", social = "Off duty"}.get(plan, "")
	return w.note if w.note != "" else "At work"


static func _text(h: Control, t: String, w: float, c := UiKit.BONE, px := 20) -> void:
	var l := UiKit.label(t, px, c)
	l.custom_minimum_size.x = w
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	h.add_child(l)


static func _row(page: Control) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	page.add_child(h)
	return h


static func works(page: VBoxContainer, game: Gameplay) -> void:
	page.add_child(UiKit.label("Upkeep of all places: %d coins a day. The notice board at each building shows the same page." % game.production.upkeep(), 20, UiKit.DIM))
	for p: Workplace in game.production.works.values():
		if p.id == "bench":
			continue
		var h := _row(page)
		_text(h, p.def.title, 270, UiKit.GOLD if p.owned else UiKit.DIM, 23)
		if not p.owned:
			_text(h, "Not built yet", 560, UiKit.DIM)
		else:
			var crew := game.production.crew_of(p.id)
			var state: String = "Nobody works here" if crew.is_empty() else ", ".join(crew.map(func(w: Worker) -> String: return "%s: %s" % [w.name.get_slice(" ", 0), doing(w, game).to_lower()]))
			_text(h, "Level %d, %d orders. %s" % [p.level, p.queue.size(), state], 560)
		h.add_child(GamePanel.small_button("Open", func() -> void: game.ui.open_works(p.id), 110))


static func staff(page: VBoxContainer, game: Gameplay, wanted: String) -> void:
	var prod := game.production
	page.add_child(UiKit.label("%d people, wages %d coins a day, paid every morning. Room for %d: you have %d beds, and your name draws %d." % [prod.staff().size(), prod.wages(), prod.staff_limit(), game.property.beds(), Production.STAFF_MAX[game.book.rank()]], 21, UiKit.DIM))
	for w in prod.staff():
		var h := _row(page)
		_text(h, "%s\n%s, %s" % [w.name, WorksData.trades()[w.trade].title, Worker.skill_name(w.skill()).to_lower()], 270, UiKit.GOLD)
		h.add_child(GamePanel.bar(w.skill(), UiKit.MOSS, 90))
		_text(h, "%d a day%s\n%s" % [w.wage(), ", %d days owed" % w.owed if w.owed > 0 else "", doing(w, game)], 460)
		h.add_child(GamePanel.small_button("Talk", func() -> void: game.ui.open_hire(w), 110))
	page.add_child(UiKit.label("Looking for work today", 25, UiKit.GOLD, true))
	if prod.applicants.is_empty():
		page.add_child(UiKit.label("Nobody has asked for work today. People come to a place with a bed for them, and wait by the notice board.", 20, UiKit.DIM))
	var free: Array = prod.people.values().filter(func(w: Worker) -> bool: return not w.hired())
	if wanted != "":
		page.add_child(UiKit.label("Best for: %s" % WorksData.trades()[wanted].title, 20, UiKit.MOSS))
		free.sort_custom(func(a: Worker, b: Worker) -> bool: return a.skill(wanted) > b.skill(wanted))
	for w: Worker in free:
		var h := _row(page)
		_text(h, "%s\n%s" % [w.name, w.job.capitalize() if w.job != "idler" else "Without a trade"], 270)
		var best: Array = WorksData.trades().keys()
		best.sort_custom(func(a: String, b: String) -> bool: return w.skill(a) > w.skill(b))
		if wanted != "":
			best.erase(wanted)
			best.push_front(wanted)
		_text(h, ", ".join(best.slice(0, 3).map(func(t: String) -> String: return "%s: %s" % [String(WorksData.trades()[t].title).to_lower(), Worker.skill_name(w.skill(t)).to_lower()])), 580, UiKit.DIM)
		h.add_child(GamePanel.small_button("Send for them", func() -> void: game.ui.open_hire(w), 140))
