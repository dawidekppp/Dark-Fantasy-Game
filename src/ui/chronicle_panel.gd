class_name ChroniclePanel
extends GamePanel
## The journal: goals, contracts, places and creatures.

var page := "Goals"
var _tabs := HBoxContainer.new()
var _list := VBoxContainer.new()
var _scroll: ScrollContainer


func fill() -> void:
	_tabs.add_theme_constant_override("separation", 6)
	body.add_child(_tabs)
	_list.add_theme_constant_override("separation", 10)
	_scroll = GamePanel.scroll(_list, 600, 1040)
	body.add_child(_scroll)
	refresh()


func refresh() -> void:
	GamePanel.clear(_tabs)
	GamePanel.clear(_list)
	sub.text = "Day %d" % game.world.env.day
	for t: String in ["Goals", "Contracts", "Places", "Creatures"]:
		var b := GamePanel.small_button(t, func() -> void:
			page = t
			_scroll.scroll_vertical = 0
			refresh(), 170)
		b.disabled = page == t
		_tabs.add_child(b)
	call("_show_" + page.to_lower())


func _show_goals() -> void:
	var g := game.goals
	var now := g.chapter()
	if now == Goals.CHAPTERS.size():
		StaffList._text(_list, "Every goal is done. The shop and the whole valley are yours to shape.", 1000, UiKit.MOSS)
	for i in range(mini(now, Goals.CHAPTERS.size() - 1), -1, -1):
		_list.add_child(UiKit.label("%d.  %s" % [i + 1, Goals.CHAPTERS[i][0]], 27, UiKit.GOLD, true))
		for e: Array in Goals.CHAPTERS[i][1]:
			var ok := g.done.has(e[0])
			var h := StaffList._row(_list)
			h.add_child(Tick.new(ok))
			var v := VBoxContainer.new()
			v.custom_minimum_size.x = 700
			h.add_child(v)
			v.add_child(UiKit.label(e[1], 22, UiKit.DIM if ok else UiKit.BONE))
			if ok:
				continue
			StaffList._text(v, e[2], 700, UiKit.DIM, 19)
			if e[0] in ["rank", "renown"]:
				h.add_child(UiKit.label("Now: %s" % ShopBook.RANKS[game.book.rank()].to_lower(), 19, UiKit.DIM))
			elif e[3] > 1:
				h.add_child(GamePanel.bar(float(g.value(e[0])) / e[3], UiKit.GOLD, 130))
				h.add_child(UiKit.label("%d / %d" % [mini(g.value(e[0]), e[3]), e[3]], 19, UiKit.DIM))
			h.add_child(UiKit.label("%d coins" % e[4], 19, UiKit.GOLD))
	if now + 1 < Goals.CHAPTERS.size():
		_list.add_child(UiKit.label("Next chapter: %s" % Goals.CHAPTERS[now + 1][0], 20, UiKit.DIM))


func _show_contracts() -> void:
	if game.contracts.taken.is_empty():
		StaffList._text(_list, "No contracts taken. They hang on the board by the road, in front of your shop.", 1000, UiKit.DIM)
	for c in game.contracts.taken:
		BoardPanel.contract_row(_list, game, c, refresh, false, false)
	_list.add_child(UiKit.label("%d contracts completed so far." % game.contracts.finished, 20, UiKit.DIM))


func _show_places() -> void:
	var chart := game.chart
	var me := game.world.player.global_position
	var at := Vector2(me.x, me.z)
	var list := game.world.data.pois.filter(func(p: Dictionary) -> bool: return chart.knows(p.id))
	sub.text = "%d of %d places visited, %d more known by name, %.1f%% of the map explored" % [game.world.places.found.size(), game.world.data.pois.size() - game.world.data.pois.filter(func(p: Dictionary) -> bool: return p.type in WildPlaces.SECRET and not chart.knows(p.id)).size(), chart.heard.size(), game.world.world_map.explored_fraction() * 100.0]
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return at.distance_squared_to(Vector2(a.x, a.z)) < at.distance_squared_to(Vector2(b.x, b.z)))
	for p: Dictionary in list:
		var h := StaffList._row(_list)
		var been := chart.is_found(p.id)
		var ic := BoardPanel.MarkIcon.new(40.0)
		ic.what = PlaceInfo.icon(p.type)
		ic.ink = UiKit.GOLD if been else UiKit.DIM
		h.add_child(ic)
		var v := VBoxContainer.new()
		v.custom_minimum_size.x = 690
		h.add_child(v)
		v.add_child(UiKit.label("%s%s" % [p.name, "" if been else "   not visited yet"], 22, UiKit.BONE if been else UiKit.DIM))
		StaffList._text(v, "%s. %s" % [PlaceInfo.title(p.type), PlaceInfo.text(p.type) if been else PlaceInfo.DANGER[PlaceInfo.danger(p.type)] + "."], 690, UiKit.DIM, 19)
		var w := Vector2(p.x, p.z)
		var l := UiKit.label("%s\n%s" % [PlaceInfo.distance_text(at.distance_to(w)), PlaceInfo.bearing(at, w)], 19, UiKit.DIM)
		l.custom_minimum_size.x = 110
		h.add_child(l)
		h.add_child(GamePanel.small_button("On compass" if chart.target.get("place", "") == p.id else "Track", func() -> void:
			chart.track_place(p.id)
			refresh(), 130))


func _show_creatures() -> void:
	StaffList._text(_list, "Animals you came close to, and what you learned from those you brought down.", 1000, UiKit.DIM)
	for id in Species.all():
		var d := Species.of(id)
		var n: int = game.beasts.get(String(id), 0)
		var h := StaffList._row(_list)
		if not game.seen_beasts.has(String(id)):
			StaffList._text(h, "Unknown", 260, UiKit.DIM, 23)
			continue
		StaffList._text(h, d.title, 260, UiKit.GOLD, 23)
		var mood: String = ["Runs from people.", "Attacks when you come too close.", "Hunts, in a pack when it can.", "Lies in wait.", "Harmless."][d.temper]
		var hours: String = ["", " Out by day.", " Out at night."][d.hours]
		var land := ", ".join(d.biomes.keys().map(func(k: int) -> String: return Biomes.of(k).title))
		var facts := "%s. %s%s Lives in: %s." % [SpeciesDef.SIZE_NAMES[d.size_class], mood, hours, land]
		if d.note != "":
			facts = "%s. %s Lives in: %s." % [SpeciesDef.SIZE_NAMES[d.size_class], d.note, land]
		if n > 0:
			facts += "\nBrought down %d. Yields %s." % [n, ", ".join(d.drops.keys().map(func(k: StringName) -> String: return Items.of(k).title.to_lower()))]
			if d.damage > 0.0:
				facts += " Strikes for about %d%s." % [roundi(d.damage), " with venom" if d.venom > 0.0 else ""]
		StaffList._text(h, facts, 740, UiKit.BONE if n > 0 else UiKit.DIM)


class Tick extends Control:
	var on := false

	func _init(v: bool) -> void:
		on = v
		custom_minimum_size = Vector2(30, 30)

	func _draw() -> void:
		draw_rect(Rect2(5, 7, 17, 17), Color(UiKit.GOLD, 0.7), false, 1.5)
		if on:
			draw_polyline(PackedVector2Array([Vector2(8, 15), Vector2(13, 21), Vector2(25, 5)]), UiKit.MOSS, 3.0, true)
