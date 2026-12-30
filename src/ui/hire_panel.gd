class_name HirePanel
extends GamePanel
## A talk about work with one villager: which trade, what it costs, and later what they should do.

var worker: Worker
var _list := VBoxContainer.new()


func fill() -> void:
	_list.add_theme_constant_override("separation", 9)
	body.add_child(GamePanel.scroll(_list, 600, 900))
	refresh()


func _say(t: String, c := UiKit.BONE, px := 21) -> void:
	var l := UiKit.label(t, px, c, px >= 25)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 860
	_list.add_child(l)


func refresh() -> void:
	GamePanel.clear(_list)
	sub.text = "%d coins in your purse" % game.book.money
	if worker.hired():
		_hired()
	else:
		_offers()


func _hired() -> void:
	var t: Dictionary = WorksData.trades()[worker.trade]
	_say(t.title, UiKit.GOLD, 27)
	_say(t.text)
	_say("%s with %d%% of what a master knows. Wage %d coins a day.%s" % [Worker.skill_name(worker.skill()), roundi(worker.skill() * 100.0), worker.wage(), "  Owed: %d days." % worker.owed if worker.owed > 0 else ""])
	_say("Now: %s" % StaffList.doing(worker, game).to_lower(), UiKit.MOSS)
	_say("Pieces handled so far: %d" % worker.pieces, UiKit.DIM)
	if worker.trade == "gatherer":
		_say("Bring me", UiKit.GOLD, 25)
		var h := GridContainer.new()
		h.columns = 3
		for k: String in WorkDuties.FINDS:
			var b := GamePanel.small_button(WorkDuties.FINDS[k].title, func() -> void:
				worker.task = k
				refresh(), 280)
			b.disabled = worker.task == k
			h.add_child(b)
		_list.add_child(h)
	elif worker.trade == "cashier":
		_list.add_child(GamePanel.small_button("Empty places: %s" % ("put out new goods" if worker.fill else "leave them to me"), func() -> void:
			worker.fill = not worker.fill
			refresh(), 420))
	elif worker.place != "":
		_list.add_child(GamePanel.small_button("Orders for the %s" % String(game.production.works[worker.place].def.title).to_lower(), func() -> void: ui.open_works(worker.place), 420))
	_list.add_child(GamePanel.small_button("End the work", func() -> void:
		game.production.dismiss(worker)
		refresh(), 420))


func _offers() -> void:
	_say("\"What would you have me do?\"")
	_say("The first day is paid now, every further day in the morning. After two days without wages people leave.", UiKit.DIM, 19)
	var trades: Array = WorksData.trades().keys()
	trades.sort_custom(func(a: String, b: String) -> bool: return worker.skill(a) > worker.skill(b))
	for k: String in trades:
		var t: Dictionary = WorksData.trades()[k]
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 14)
		StaffList._text(h, "%s\n%s" % [t.title, t.text], 400)
		h.add_child(GamePanel.bar(worker.skill(k), UiKit.MOSS, 100))
		StaffList._text(h, Worker.skill_name(worker.skill(k)), 90, UiKit.DIM)
		var why := game.production.hire_problem(worker, k)
		var b := GamePanel.small_button("Hire, %d a day" % worker.wage(k) if why == "" else why, func() -> void:
			if game.production.hire(worker, k):
				game.sound(&"coins")
				game.world.hud.toast("%s starts with the next working hour." % worker.name)
			refresh(), 250)
		b.disabled = why != ""
		b.clip_text = true
		b.tooltip_text = why
		h.add_child(b)
		_list.add_child(h)
