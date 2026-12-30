class_name ReturnPanel
extends GamePanel
## At the wagon: what was gathered so far, and the choice to stay or go home.

var run: ExpeditionRun


func fill() -> void:
	sub.text = "%s, %s in the field" % [run.place.name, ExpeditionPanel.hours_text(maxf(run.hours_out(), 1.0))]
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 26)
	body.add_child(h)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	h.add_child(v)
	var goods := run.haul()
	v.add_child(UiKit.label("Coming home with you, worth about %d coins" % run.value(goods), 22))
	var g := GamePanel.grid(8)
	for s in goods:
		var slot := ItemSlot.new(s)
		slot.hovered.connect(_hover)
		g.add_child(slot)
	for i in maxi(24 - goods.size(), 0):
		g.add_child(ItemSlot.new(null))
	v.add_child(GamePanel.scroll(g, 400, 780))
	v.add_child(UiKit.label("Goods in the wagon are safe. If you fall out there, half of what you carry is lost.", 20, UiKit.DIM))
	var left := run.unseen()
	v.add_child(UiKit.label("You have seen every place in this land." if left == 0 else "At least %d place%s here you have not seen. This land will not wait for you once you leave." % [left, "" if left == 1 else "s"], 20, UiKit.DIM))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.add_child(UiKit.button("Stay longer", func() -> void: ui.close(), 220))
	row.add_child(UiKit.button("Load the wagon", func() -> void: ui.open_transfer(run.hold), 220))
	row.add_child(UiKit.button("Drive home   (%s)" % ExpeditionPanel.hours_text(run.place.hours), run.go_home, 320))
	v.add_child(row)
	card = ItemCard.new(290)
	h.add_child(card)
