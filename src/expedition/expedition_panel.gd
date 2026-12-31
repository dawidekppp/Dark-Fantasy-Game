class_name ExpeditionPanel
extends GamePanel
## The window behind WYRUSZ: choose a region and how deep to go, see what to expect, then leave.

var kind := "temperate"
var tier := 1
var _list := VBoxContainer.new()
var _page := VBoxContainer.new()
var _leaving := false


func fill() -> void:
	sub.text = "Where to?"
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 26)
	body.add_child(h)
	_list.add_theme_constant_override("separation", 7)
	h.add_child(GamePanel.scroll(_list, 690, 400))
	_page.custom_minimum_size = Vector2(760, 690)
	_page.add_theme_constant_override("separation", 11)
	h.add_child(_page)
	var last := game.journeys.record(kind)
	tier = game.journeys.depth(kind) if int(last.visits) > 0 else 1
	refresh()


func choose(k: String) -> void:
	kind = k
	tier = game.journeys.depth(k) if game.journeys.locked(k) == "" else 1
	refresh()


func refresh() -> void:
	GamePanel.clear(_list)
	GamePanel.clear(_page)
	for k: String in Regions.kinds():
		_list.add_child(_entry(k))
	_describe()


func _entry(k: String) -> Control:
	var def := Regions.of(k)
	var shut := game.journeys.locked(k) != ""
	var b := Button.new()
	b.custom_minimum_size = Vector2(382, 78)
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(choose.bind(k))
	if k == kind:
		b.add_theme_stylebox_override("normal", UiKit.box(Color(0.24, 0.19, 0.12, 1.0), UiKit.GOLD, 1, 11.0))
	var row := HBoxContainer.new()
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 7)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 12)
	b.add_child(row)
	var t := picture(k, Vector2(106, 62))
	t.modulate = Color(0.32, 0.32, 0.34) if shut else Color.WHITE
	row.add_child(t)
	var v := VBoxContainer.new()
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", -2)
	v.add_child(UiKit.label(def.title, 20, UiKit.DIM if shut else UiKit.BONE, true))
	var seen := int(game.journeys.record(k).visits)
	v.add_child(UiKit.label("Not open to you yet" if shut else ("%s, %s" % [Regions.DANGER[int(def.danger)].to_lower().capitalize(), "never visited" if seen == 0 else "visited %d time%s" % [seen, "" if seen == 1 else "s"]]), 17, UiKit.DIM))
	for l: Label in v.get_children():
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(v)
	return b


static func picture(k: String, size: Vector2) -> TextureRect:
	var t := TextureRect.new()
	var path := "res://assets/ui/regions/%s.jpg" % k
	if ResourceLoader.exists(path):
		t.texture = load(path)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	t.custom_minimum_size = size
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t


func _describe() -> void:
	var def := Regions.of(kind)
	var book := game.journeys
	var shut := book.locked(kind)
	var place := book.offer(kind, tier, Session.world_seed)
	var pic := picture(kind, Vector2(760, 210))
	if shut != "":
		pic.modulate = Color(0.35, 0.35, 0.38)
	_page.add_child(pic)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 16)
	top.add_child(UiKit.label(def.title if shut != "" else place.name, 31, UiKit.GOLD, true))
	var where := UiKit.label(shut if shut != "" else def.title, 20, UiKit.BLOOD.lightened(0.35) if shut != "" else UiKit.DIM)
	where.size_flags_vertical = Control.SIZE_SHRINK_END
	top.add_child(where)
	_page.add_child(top)
	StaffList._text(_page, def.text, 760, UiKit.BONE, 21)
	var depths := HBoxContainer.new()
	depths.add_theme_constant_override("separation", 8)
	for d in [1, 2, 3]:
		var b := GamePanel.small_button(Regions.DEPTHS[d - 1], func() -> void:
			tier = d
			refresh(), 246)
		b.disabled = shut != "" or d > book.depth(kind)
		b.tooltip_text = "" if d <= book.depth(kind) else "Come back alive from the part before it first."
		if d == tier and not b.disabled:
			b.add_theme_stylebox_override("normal", UiKit.box(Color(0.26, 0.20, 0.13, 1.0), UiKit.GOLD, 1, 8.0))
		depths.add_child(b)
	_page.add_child(depths)
	StaffList._text(_page, Regions.DEPTH_TEXT[tier - 1], 760, UiKit.DIM, 19)
	var facts := GridContainer.new()
	facts.columns = 2
	facts.add_theme_constant_override("h_separation", 20)
	facts.add_theme_constant_override("v_separation", 7)
	_page.add_child(facts)
	var danger := Regions.danger(kind, tier)
	_fact(facts, "Danger", Pips.new(danger, Regions.DANGER[danger]))
	_fact(facts, "The way", UiKit.label("%s there and the same back" % hours_text(place.hours * ExpeditionRun.haste(game)), 20))
	var land := Conditions.land_of(place)
	_fact(facts, "The land", UiKit.label("About %.1f km across%s" % [Regions.radius(tier) * 2.0 / 1000.0, ". %s: %s" % [land.title, land.text] if land.title != "" else ""], 20))
	var event := Conditions.event_of(place)
	var news := UiKit.label("%s. %s" % [event.title, event.text], 20, UiKit.BONE if event.id == "quiet" else UiKit.GOLD)
	news.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	news.custom_minimum_size.x = 580
	_fact(facts, "Travellers say", news)
	var beasts := PackedStringArray()
	for d in Regions.beasts(kind):
		if d.damage > 0.0:
			beasts.append(d.title if game.seen_beasts.has(String(d.id)) else "Something unknown")
	var shown := PackedStringArray()
	for s in beasts:
		if not shown.has(s):
			shown.append(s)
	_fact(facts, "Lives there", UiKit.label(", ".join(shown.slice(0, 4)) if not shown.is_empty() else "Nothing worse than bad weather", 20))
	var goods := HBoxContainer.new()
	goods.add_theme_constant_override("separation", 5)
	for id: String in def.goods:
		var i := WorksPanel.icon(StringName(id), 46)
		i.tooltip_text = Items.of(StringName(id)).title
		i.mouse_filter = Control.MOUSE_FILTER_STOP
		goods.add_child(i)
	_fact(facts, "Worth bringing", goods)
	var room := game.pack.max_bulk - game.pack.bulk()
	var hold := " plus %d l in the wagon" % int(ExpeditionRun.wagon_room(game)) + (" and %d l in the handcart" % int(game.cart.cargo.max_bulk - game.cart.cargo.bulk()) if game.cart else "")
	var road := HBoxContainer.new()
	road.add_theme_constant_override("separation", 8)
	for id: String in ExpeditionBook.PROVISIONS:
		var p: Dictionary = ExpeditionBook.PROVISIONS[id]
		var price := ExpeditionBook.provision_cost(id, danger)
		var b := GamePanel.small_button("%s  %d" % [p.title, price], func() -> void:
			if id in book.provisions:
				book.provisions.erase(id)
			else:
				book.provisions.append(id)
			refresh(), 172 if id != "healer" else 226)
		b.tooltip_text = p.text
		b.disabled = shut != ""
		if id in book.provisions and not b.disabled:
			b.add_theme_stylebox_override("normal", UiKit.box(Color(0.26, 0.20, 0.13, 1.0), UiKit.GOLD, 1, 8.0))
		road.add_child(b)
	_fact(facts, "Take along", road)
	_fact(facts, "Room for goods", UiKit.label("%d l in the pack%s" % [int(room), hold], 20, UiKit.BONE if room > 25.0 else Color(0.88, 0.52, 0.3)))
	var gap := Control.new()
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_page.add_child(gap)
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 18)
	foot.alignment = BoxContainer.ALIGNMENT_END
	_page.add_child(foot)
	var coins := _price()
	var note := UiKit.label("The driver knows the way and asks for nothing" if coins == 0 else "This journey costs %d coins. You have %d." % [coins, game.book.money], 20, UiKit.DIM)
	note.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	foot.add_child(note)
	var go := UiKit.button("WYRUSZ", _leave, 240)
	go.add_theme_font_override("font", UiKit.title_font())
	go.add_theme_font_size_override("font_size", 26)
	go.disabled = shut != "" or coins > game.book.money
	foot.add_child(go)


func _fact(g: GridContainer, name_text: String, what: Control) -> void:
	var l := UiKit.label(name_text, 20, UiKit.DIM)
	l.custom_minimum_size.x = 150
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	g.add_child(l)
	what.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	g.add_child(what)


static func hours_text(h: float) -> String:
	return "%d hour%s" % [roundi(h), "" if roundi(h) == 1 else "s"]


func _price() -> int:
	return game.journeys.provisions.reduce(func(n: int, id: String) -> int: return n + ExpeditionBook.provision_cost(id, Regions.danger(kind, tier)), ExpeditionBook.cost(kind, tier))


func _leave() -> void:
	if _leaving:
		return
	_leaving = true
	var place := game.journeys.offer(kind, tier, Session.world_seed)
	place.provisions = game.journeys.provisions.duplicate()
	var coins := _price()
	if coins > 0:
		game.book.spend(coins)
	ExpeditionRun.depart(game, place)


class Pips extends HBoxContainer:
	## Danger as marks, with the word beside them.
	func _init(n: int, text: String) -> void:
		add_theme_constant_override("separation", 5)
		for i in 6:
			var c := ColorRect.new()
			c.custom_minimum_size = Vector2(20, 9)
			c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			c.color = UiKit.MOSS.lerp(Color(0.78, 0.16, 0.10), i / 5.0) if i < n else Color(0.2, 0.19, 0.17, 0.7)
			add_child(c)
		add_child(UiKit.label("  " + text, 20))
