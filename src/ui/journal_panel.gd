class_name JournalPanel
extends GamePanel
## The alchemy journal: mixtures, hints for the unknown ones, and what every reagent is known to do.

var page := "Mixtures"
var _tabs := HBoxContainer.new()
var _list := VBoxContainer.new()


func fill() -> void:
	body.add_child(_tabs)
	_tabs.add_theme_constant_override("separation", 6)
	_list.add_theme_constant_override("separation", 8)
	body.add_child(GamePanel.scroll(_list, 600, 1000))
	refresh()


func refresh() -> void:
	var a := game.alchemy
	sub.text = "%d of %d mixtures, %d of %d reagents understood" % [a.known.size(), Alchemy.potions().size(), a.lore.size(), Alchemy.reagents().size()]
	GamePanel.clear(_tabs)
	GamePanel.clear(_list)
	for t: String in ["Mixtures", "Reagents"]:
		var b := GamePanel.small_button(t, func() -> void:
			page = t
			refresh(), 170)
		b.disabled = page == t
		_tabs.add_child(b)
	if page == "Mixtures":
		_mixtures(a)
	else:
		_reagents(a)


func _mixtures(a: AlchemyBook) -> void:
	StaffList._text(_list, "A mixture forms when the powders together pull the right way and are strong enough. Many ways lead to the same bottle.", 960, UiKit.DIM)
	for p: PotionDef in Alchemy.potions().values():
		var h := StaffList._row(_list)
		if not a.known.has(p.id):
			StaffList._text(h, "Unknown mixture\n\"%s\"" % p.hint, 900, UiKit.DIM)
			continue
		h.add_child(WorksPanel.icon(p.id, 64))
		var usual := ", ".join(p.usual.keys().map(func(k: StringName) -> String: return "%d x %s" % [p.usual[k], Items.of(k).title.to_lower()]))
		var brewed := "" if not a.brewed.has(p.id) else "  Made %d, best %s." % [a.brewed[p.id], ItemStack.TIERS[ItemStack.tier_of(a.best.get(p.id, 0.0))].to_lower()]
		StaffList._text(h, "%s   %s\nBase: %s. Usual way: %s. %s heat for %d seconds.%s" % [p.title(), Tonics.does(p.id), Items.of(p.base).title.to_lower(), usual, _heat(p.band), p.time, brewed], 880)


static func _heat(band: Vector2) -> String:
	var m := (band.x + band.y) * 0.5
	return "Barely any" if m < 0.2 else ("Gentle" if m < 0.4 else ("Middling" if m < 0.6 else ("Strong" if m < 0.8 else "Fierce")))


func _reagents(a: AlchemyBook) -> void:
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 24)
	_list.add_child(g)
	for id: StringName in Alchemy.reagents():
		var h := StaffList._row(g)
		var seen := a.lore.has(id)
		var ic := WorksPanel.icon(id, 44)
		ic.modulate.a = 1.0 if seen else 0.35
		h.add_child(ic)
		StaffList._text(h, "%s\n%s" % [Items.of(id).title, Alchemy.describe(Alchemy.reagents()[id]).capitalize() if seen else "Grind it to learn what it does"], 400, UiKit.BONE if seen else UiKit.DIM, 19)
