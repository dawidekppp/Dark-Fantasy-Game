class_name AlchemyView
extends WorkView
## The alchemist's bench: grind in the mortar, choose a base, keep the furnace at the right heat, pour off in time.

const HELP := "Click a reagent to put it in the mortar, right click drops it whole into the flask.\nGrind with circles while the left button is held. Hold Space for the bellows, C for the damper."

var bench: LabBench
var flask: Flask
var mortar: ItemStack
var _stroke := 0.0
var _bubble := 0.0
var worked := 0.0                  ## Turns of the pestle.
var pinned: PotionDef
var _facts := VBoxContainer.new()
var _gauge := HeatGauge.new()
var _essence := EssenceGauge.new()
var _state := UiKit.label("", 23, UiKit.BONE)
var _grinding := false
var _last_angle := 0.0
var _blow := false
var _damp := false
var _key := []
var _tick := 0.0


func enter(u: GameUi) -> void:
	bench = u.game.sites.lab
	flask = u.game.alchemy.flask
	frame(u, "Alchemist's bench", HELP, bench.to_global(Vector3(-1.0, 2.1, 0.75)), bench.to_global(Vector3(-2.75, 1.12, 0.05)))
	side.add_child(_state)
	side.add_child(_gauge)
	side.add_child(_essence)
	side.add_child(_facts)
	refresh()


func leave() -> void:
	if mortar:
		_scrape_out(game.pack)
	bench.show_mortar(null, 0.0)
	super()


func keeps_key(_e: InputEvent) -> bool:
	return false


func shelves() -> Array[Inventory]:
	var p := game.production.works.alchemy
	return [p.input, p.output, game.pack]


func refresh() -> void:
	GamePanel.clear(strip)
	for inv in shelves():
		for s in inv.stacks:
			if Alchemy.is_reagent(s.id) and s.fresh > 0.05:
				var sl := ItemSlot.new(s)
				sl.tooltip_text = "%s\n%s\n%s" % [s.title(), Alchemy.describe(Alchemy.reagents().get(s.id, Vector3.ZERO)) if game.alchemy.lore.has(s.id) else "Nobody has told you what it does. Grind it.", inv.title]
				sl.clicked.connect(_on_reagent.bind(inv))
				strip.add_child(sl)
	if strip.get_child_count() == 0:
		strip.add_child(UiKit.label("No herbs, minerals or beast parts in the supplies or your pack.", 21, UiKit.DIM))
	GamePanel.clear(buttons)
	var into := GamePanel.small_button("Tip the mortar into the flask", tip, 0)
	into.disabled = mortar == null or flask.count() + mortar.count > Flask.SPACE
	buttons.add_child(into)
	for b in Alchemy.BASES:
		var n := _count(b)
		var bt := GamePanel.small_button("%s%s" % [Items.of(b).title, "" if b == &"water" else " (%d)" % n], pour.bind(b))
		bt.disabled = flask.base != &"" or (n == 0 and b != &"water")
		buttons.add_child(bt)
	for f: StringName in [&"firewood", &"coal"]:
		var n := _count(f)
		var bt := GamePanel.small_button("Burn %s (%d)" % [Items.of(f).title.to_lower(), n], stoke.bind(f))
		bt.disabled = n == 0 or flask.fuel > 150.0
		buttons.add_child(bt)
	for e: Array in [["Bellows  Space", func(on: bool) -> void: _blow = on], ["Damper  C", func(on: bool) -> void: _damp = on]]:
		var bt := GamePanel.small_button(e[0], func() -> void: pass)
		bt.button_down.connect(e[1].bind(true))
		bt.button_up.connect(e[1].bind(false))
		buttons.add_child(bt)
	var out := GamePanel.small_button("Pour it off", bottle)
	out.disabled = flask.is_empty()
	buttons.add_child(out)
	buttons.add_child(GamePanel.small_button("Journal", func() -> void: ui.open_journal()))
	_show_facts()


func _count(id: StringName) -> int:
	return shelves().reduce(func(a: int, i: Inventory) -> int: return a + i.count(id), 0) + (game.shop.storage.count(id) if id in [&"firewood", &"coal"] else 0)


func _take(id: StringName) -> ItemStack:
	for inv: Inventory in shelves() + ([game.shop.storage] as Array[Inventory] if id in [&"firewood", &"coal"] else [] as Array[Inventory]):
		for s in inv.stacks:
			if s.id == id:
				return inv.take(s, 1)
	return null


func _on_reagent(slot: ItemSlot, button: int, _shift: bool, inv: Inventory) -> void:
	var s := slot.stack
	if s not in inv.stacks:
		return
	if button == MOUSE_BUTTON_RIGHT or s.prep == &"grind" or s.id == &"grain":
		if flask.count() < Flask.SPACE:
			flask.add(inv.take(s, 1))
			game.sound(&"splash")
	elif mortar == null or (mortar.id == s.id and mortar.count < 4):
		var one := inv.take(s, 1)
		if mortar == null:
			mortar = one
		else:
			mortar.absorb(one)
		worked *= 0.6
		game.sound(&"place")
	else:
		game.world.hud.toast("Empty the mortar first.")
		ui.notice("The mortar is full of something else.")
	refresh()


func pour(id: StringName) -> void:
	var s := ItemStack.make(&"water", 1, 0.5) if id == &"water" else _take(id)
	if s and flask.base == &"":
		flask.pour_base(s)
		game.sound(&"splash")
		game.sound(&"glass", Vector3.INF, -8.0)
	refresh()


func stoke(id: StringName) -> void:
	if _take(id):
		flask.fuel += 110.0 if id == &"firewood" else 190.0
		flask.fire = maxf(flask.fire, 0.22)
		game.sound(&"crate")
	refresh()


## Pestle work: turns of the hand.
func grind(turns: float) -> void:
	if mortar == null:
		return
	worked += absf(turns)
	_stroke += absf(turns)
	if _stroke > 0.45:
		_stroke = 0.0
		game.sound(&"mortar", Vector3.INF, -4.0)
	bench.grind_angle += turns * TAU
	mortar.prep = &"grind"
	mortar.prep_quality = smoothstep(0.0, 4.0 + mortar.count * 1.6, worked)
	if mortar.prep_quality > 0.35 and game.alchemy.study(mortar.id):
		ui.notice("%s: %s" % [Items.of(mortar.id).title, Alchemy.describe(Alchemy.reagents()[mortar.id])], mortar.id)
		refresh()


func tip() -> void:
	if mortar and flask.count() + mortar.count <= Flask.SPACE:
		flask.add(mortar)
		mortar = null
		worked = 0.0
		game.sound(&"splash")
	refresh()


func _scrape_out(to: Inventory) -> void:
	hand_over(mortar, to)
	mortar = null
	worked = 0.0


func bottle() -> void:
	var place := game.production.works.alchemy
	var res := flask.pour_off(place.level)
	if res.potion:
		var p: PotionDef = res.potion
		game.alchemy.note_brewed(p.id, res.stack.count, res.stack.quality)
		place.made += res.stack.count
		game.alchemy.learn(p.id)
	if res.stack:
		var shown: ItemStack = res.stack.copy()
		hand_over(res.stack, place.output)
		show_result(shown, res.notes)
	else:
		flask.clear()
	game.sound(&"glass")
	refresh()


func _show_facts() -> void:
	GamePanel.clear(_facts)
	if mortar:
		line(_facts, "Mortar: %d x %s, %s" % [mortar.count, Items.of(mortar.id).title.to_lower(), "whole" if worked < 0.5 else ("coarse" if mortar.prep_quality < 0.5 else ("fine" if mortar.prep_quality < 0.92 else "fine as dust"))], UiKit.TIDE)
	if not flask.solids.is_empty():
		line(_facts, "Flask: " + ", ".join(flask.solids.keys().map(func(k: StringName) -> String: return "%d x %s" % [flask.solids[k], Items.of(k).title.to_lower()])))
	var now := flask.potion()
	if now:
		line(_facts, "This is becoming: %s" % (now.title() if game.alchemy.known.has(now.id) else "something new"), UiKit.MOSS)
	var known: Array = Alchemy.potions().values().filter(func(p: PotionDef) -> bool: return game.alchemy.known.has(p.id))
	if pinned == null:
		pinned = known[0]
	var pick := OptionButton.new()
	pick.focus_mode = Control.FOCUS_NONE
	for p: PotionDef in known:
		pick.add_item(p.title())
	pick.selected = known.find(pinned)
	pick.item_selected.connect(func(i: int) -> void:
		pinned = known[i]
		_show_facts())
	_facts.add_child(pick)
	line(_facts, "%s, with %s" % [Items.of(pinned.base).title, ", ".join(pinned.usual.keys().map(func(k: StringName) -> String: return "%d x %s" % [pinned.usual[k], Items.of(k).title.to_lower()]))])
	line(_facts, "\"%s\"" % pinned.hint, UiKit.DIM)
	_gauge.band = pinned.band
	_essence.aim = pinned.aim


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		_grinding = e.pressed and mortar != null
		_last_angle = _angle()


func _angle() -> float:
	return (get_viewport().get_mouse_position() - on_screen(bench.to_global(LabBench.MORTAR + Vector3(0, 0.1, 0)))).angle()


func _process(delta: float) -> void:
	_bubble -= delta
	if flask and flask.fire > 0.3 and flask.base != &"" and _bubble <= 0.0:
		_bubble = randf_range(1.0, 1.6)
		game.sound(&"bubble", Vector3.INF, -14.0 + flask.fire * 8.0)
	if _grinding:
		var a := _angle()
		grind(clampf(angle_difference(_last_angle, a), -0.8, 0.8) / TAU)
		_last_angle = a
	var typing := not game.world.player.controls_enabled
	if _blow or (typing and Input.is_physical_key_pressed(KEY_SPACE)):
		flask.bellows(delta)
		bench.press = 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.008)
	if _damp or (typing and Input.is_physical_key_pressed(KEY_C)):
		flask.damper(delta)
	bench.show_mortar(mortar, mortar.prep_quality if mortar else 0.0)
	_state.text = flask.state_text()
	_gauge.heat = flask.heat
	_gauge.fire = flask.fire
	_gauge.fuel = flask.fuel
	_gauge.t = flask.t
	_gauge.queue_redraw()
	_essence.value = flask.essence
	_essence.queue_redraw()
	_tick -= delta
	if _tick < 0.0:
		_tick = 0.3
		var key := [flask.potion(), int(mortar.prep_quality * 8.0) if mortar else -1, flask.fuel > 150.0]
		if key != _key:
			_key = key
			refresh()


class HeatGauge extends Control:
	## Heat of the flask with the band of the chosen mixture, the fire below it, and how far the brew is.
	var heat := 0.0
	var fire := 0.0
	var fuel := 0.0
	var t := 0.0
	var band := Vector2(0.3, 0.5)
	var _font := UiKit.body_font()

	func _init() -> void:
		custom_minimum_size = Vector2(390, 104)

	func _draw() -> void:
		var x0 := 80.0
		var w := size.x - x0
		for i in 3:
			var y := 6.0 + i * 34.0
			draw_string(_font, Vector2(0, y + 16), ["Heat", "Fire", "Brew"][i], HORIZONTAL_ALIGNMENT_LEFT, -1, 20, UiKit.DIM)
			draw_rect(Rect2(x0, y, w, 18), Color(0.02, 0.02, 0.02, 0.75))
			if i == 0:
				draw_rect(Rect2(x0 + band.x * w, y, (band.y - band.x) * w, 18), Color(UiKit.MOSS, 0.8))
				draw_rect(Rect2(x0 + heat * w - 2, y - 5, 5, 28), UiKit.BONE)
			elif i == 1:
				draw_rect(Rect2(x0, y, fire * w, 18), Color(0.80, 0.36, 0.12) if fuel > 0.0 else Color(0.4, 0.2, 0.12))
				draw_string(_font, Vector2(x0 + 6, y + 15), "no fuel" if fuel <= 0.0 else "%d s of fuel" % fuel, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, UiKit.BONE)
			else:
				draw_rect(Rect2(x0 + w * 1.0 / 2.6, y, w * 0.4 / 2.6, 18), Color(UiKit.MOSS, 0.8))
				draw_rect(Rect2(x0 + clampf(t / 2.6, 0.0, 1.0) * w - 2, y - 5, 5, 28), UiKit.BONE)
			draw_rect(Rect2(x0, y, w, 18), Color(0.5, 0.43, 0.3, 0.6), false, 1.0)


class EssenceGauge extends Control:
	## Three pulls of the flask. The gold mark is where the chosen mixture wants them, for the present strength.
	var value := Vector3.ZERO
	var aim := Vector3.ZERO
	var _font := UiKit.body_font()

	func _init() -> void:
		custom_minimum_size = Vector2(390, 92)

	func _draw() -> void:
		var colors := [[Color(0.35, 0.60, 0.22), Color(0.55, 0.55, 0.10)], [Color(0.85, 0.34, 0.12), Color(0.40, 0.70, 0.90)], [Color(0.62, 0.55, 0.46), Color(0.48, 0.28, 0.70)]]
		var mid := size.x * 0.5
		var span := mid - 78.0
		for i in 3:
			var y := 4.0 + i * 30.0
			draw_string(_font, Vector2(0, y + 15), Alchemy.AXES[i][1], HORIZONTAL_ALIGNMENT_LEFT, -1, 19, UiKit.DIM)
			draw_string(_font, Vector2(size.x - 70, y + 15), Alchemy.AXES[i][0], HORIZONTAL_ALIGNMENT_RIGHT, 70, 19, UiKit.DIM)
			draw_rect(Rect2(mid - span, y, span * 2.0, 16), Color(0.02, 0.02, 0.02, 0.75))
			var f := clampf(value[i] / 10.0, -1.0, 1.0)
			draw_rect(Rect2(mid + minf(f, 0.0) * span, y, absf(f) * span, 16), colors[i][0 if f > 0.0 else 1])
			draw_line(Vector2(mid, y), Vector2(mid, y + 16), UiKit.DIM)
			var want := clampf(aim[i] * maxf(value.length(), 3.0) / 10.0, -1.0, 1.0)
			draw_rect(Rect2(mid + want * span - 1.5, y - 3, 3, 22), UiKit.GOLD)
