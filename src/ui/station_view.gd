class_name StationView
extends Control
## Hands-on cooking: moves the camera to the board, bowl, pot, pan or oven and turns mouse moves into work.
##   board: put food down, cut along the marks       bowl: add, then stir in circles
##   pot: add, stir, feed the fire, take off in time  pan: add, turn once            oven: bake, take out in time

const EYES := {   ## [camera, target] in kitchen coordinates
	board = [Vector3(-2.45, 1.93, -2.62), Vector3(-2.45, 1.25, -3.3)], bowl = [Vector3(-1.35, 1.95, -2.6), Vector3(-1.35, 1.27, -3.32)], pot = [Vector3(-3.42, 2.02, -3.12), Vector3(-4.5, 1.16, -3.16)],
	pan = [Vector3(-3.35, 1.62, -3.25), Vector3(-4.2, 0.82, -3.46)], oven = [Vector3(-3.0, 1.55, -4.05), Vector3(-4.3, 1.14, -4.2)],
}
const CAMP_POT := [Vector3(-2.75, 2.15, -2.6), Vector3(-3.95, 0.95, -3.1)]
const TITLES := {board = "Cutting board", bowl = "Mixing bowl", pot = "Cooking pot", pan = "Frying pan", oven = "Bread oven", grill = "Fire grate", stove_pot = "Pot on the stove", stove_pan = "Pan on the stove"}
const HELP := {
	board = "Click food to lay it down. Move the blade over a mark and click to cut.",
	bowl = "Click food to add it. Hold the left button and stir in circles.",
	pot = "Click food to add it. Hold the left button and stir in circles. Keep the fire going.",
	pan = "Click food to add it. Turn it halfway through.",
	oven = "Click food to put it in. Take it out when it is done.",
	grill = "Click food to lay it on the grate. Turn it halfway through. Embers burn hot, so watch it.",
}

var ui: GameUi
var game: Gameplay
var kitchen: Kitchen
var kind := "pot"                  ## What kind of vessel it is.
var spot := "pot"                  ## Which one: also "stove_pot" and "stove_pan".
var vessel: KitchenVessel
var chopping: Chopping
var pinned: RecipeDef

var _cam := Camera3D.new()
var _strip := HBoxContainer.new()
var _side := VBoxContainer.new()
var _guide := VBoxContainer.new()
var _buttons := HBoxContainer.new()
var _gauge := CookGauge.new()
var _state := UiKit.label("", 23, UiKit.BONE)
var _fire_bar: ProgressBar
var _heat := HeatMark.new()
var _stir_bar: ProgressBar
var _stirring := false
var _last_angle := 0.0
var _key := []
var _result: Control


func enter(u: GameUi, k: String) -> void:
	ui = u
	game = u.game
	kitchen = game.shop.kitchen
	spot = k
	kind = k.trim_prefix("stove_")
	vessel = kitchen.vessels.get(k)
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	_place_camera()
	if kind == "board":
		chopping = Chopping.new()
		kitchen.add_child(chopping)
		chopping.setup(kitchen)
		chopping.finished.connect(_chopped)
	elif kind == "oven" and kitchen.oven_door:
		create_tween().tween_property(kitchen.oven_door, "rotation:y", -2.1, 0.5)
	_build_ui()
	refresh()


func _place_camera() -> void:
	var from := game.world.rig.camera
	_cam.fov = 52.0
	_cam.near = 0.05
	_cam.far = 9000.0
	kitchen.add_child(_cam)
	_cam.global_transform = from.global_transform
	_cam.make_current()
	game.world.player.visible = false
	game.world.hud.visible = false
	var e: Array = EYES.get(spot, [])
	if spot == "pot" and kitchen.stage == "camp":
		e = CAMP_POT
	elif e.is_empty():   # Seen from the front of the stove, or from the room side of the fire.
		var at: Node3D = kitchen.stations[spot]
		var base := kitchen.stove.global_transform if spot != kind else (kitchen.stations.fire as Node3D).global_transform
		var out := base.basis.orthonormalized() * (Vector3(0, 1.0, 0.95) if kitchen.stage != "camp" or spot != kind else Vector3(-0.15, 1.35, 1.05))
		e = [kitchen.to_local(at.global_position + out), kitchen.to_local(at.global_position + Vector3(0, 0.08, 0))]
	var goal := Transform3D(Basis.IDENTITY, e[0]).looking_at(e[1], Vector3.UP)
	var t := create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	t.tween_property(_cam, "transform", goal, 0.55)


func leave() -> void:
	if chopping:
		chopping.give_back()
		chopping.queue_free()
	if kind == "oven":
		kitchen.create_tween().tween_property(kitchen.oven_door, "rotation:y", 0.0, 0.5)
	game.world.player.visible = true
	game.world.hud.visible = true
	game.world.rig.camera.make_current()
	_cam.queue_free()
	queue_free()


func keeps_key(_e: InputEvent) -> bool:
	return false


func _build_ui() -> void:
	var top := VBoxContainer.new()
	top.set_anchors_and_offsets_preset(PRESET_TOP_LEFT, PRESET_MODE_MINSIZE, 34)
	top.add_child(UiKit.shadowed(UiKit.label(TITLES[spot], 36, UiKit.GOLD, true)))
	var help := UiKit.shadowed(UiKit.label(HELP[kind], 21, UiKit.BONE))
	top.add_child(help)
	add_child(top)
	var bottom := PanelContainer.new()
	bottom.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE, PRESET_MODE_MINSIZE, 24)
	bottom.grow_vertical = GROW_DIRECTION_BEGIN
	add_child(bottom)
	var bv := VBoxContainer.new()
	bv.add_theme_constant_override("separation", 10)
	bottom.add_child(bv)
	_buttons.add_theme_constant_override("separation", 8)
	bv.add_child(_buttons)
	var sc := ScrollContainer.new()
	sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.custom_minimum_size.y = 100
	_strip.add_theme_constant_override("separation", 6)
	sc.add_child(_strip)
	bv.add_child(sc)
	var side := PanelContainer.new()
	side.set_anchors_and_offsets_preset(PRESET_TOP_RIGHT, PRESET_MODE_MINSIZE, 28)
	side.grow_horizontal = GROW_DIRECTION_BEGIN
	add_child(side)
	_side.custom_minimum_size.x = 390
	_side.add_theme_constant_override("separation", 9)
	side.add_child(_side)
	_side.add_child(_state)
	if kind in ["pot", "pan", "oven", "grill"]:
		_side.add_child(_gauge)
		_fire_bar = GamePanel.bar(0.5, Color(0.80, 0.36, 0.12), 250)
		_heat.set_anchors_preset(Control.PRESET_FULL_RECT)
		_fire_bar.add_child(_heat)
		_side.add_child(_labelled("Fire", _fire_bar))
	if kind in ["pot", "bowl"]:
		_stir_bar = GamePanel.bar(0.0, UiKit.TIDE, 250)
		_side.add_child(_labelled("Sticking" if kind == "pot" else "Mixed", _stir_bar))
	_guide.add_theme_constant_override("separation", 4)
	_side.add_child(_guide)


func _labelled(text: String, c: Control) -> HBoxContainer:
	var h := HBoxContainer.new()
	var l := UiKit.label(text, 20, UiKit.DIM)
	l.custom_minimum_size.x = 90
	h.add_child(l)
	h.add_child(c)
	return h


func refresh() -> void:
	GamePanel.clear(_strip)
	for inv in kitchen.larders():
		for s in inv.stacks:
			var ok: bool = &"chop" in s.def().prep and s.prep == &"" if kind == "board" else vessel.accepts(s)
			if not ok:
				continue
			var sl := ItemSlot.new(s)
			sl.tooltip_text = "%s\n%s quality\n%s" % [s.title(), ItemStack.TIERS[s.tier()], inv.title]
			sl.clicked.connect(_on_ingredient.bind(inv))
			_strip.add_child(sl)
	if _strip.get_child_count() == 0:
		_strip.add_child(UiKit.label("Nothing suitable in the pantry, the cold chest or your pack.", 21, UiKit.DIM))
	GamePanel.clear(_buttons)
	if kind == "board":
		_buttons.add_child(GamePanel.small_button("Take it back", func() -> void:
			chopping.give_back()
			refresh()))
	else:
		var take := GamePanel.small_button({pot = "Ladle it out", pan = "Take it off", oven = "Take it out", grill = "Take it off", bowl = "Turn it out"}[kind], _serve, 170)
		take.disabled = vessel.contents.is_empty()
		_buttons.add_child(take)
		if kind in ["pan", "grill"]:
			var turn := GamePanel.small_button("Turn it over", func() -> void:
				vessel.turn()
				game.sound(&"sizzle")
				refresh(), 150)
			turn.disabled = vessel.contents.is_empty() or vessel.turned_at >= 0.0
			_buttons.add_child(turn)
		if kind != "bowl":
			for id: StringName in [&"branch", &"firewood", &"coal"]:
				var n := kitchen.fuel_count(id)
				var b := GamePanel.small_button("Burn %s (%d)" % [Items.of(id).title.to_lower(), n], func() -> void:
					kitchen.add_fuel(id, spot != kind)
					refresh())
				b.disabled = n == 0 or (kitchen.stove_fuel if spot != kind else kitchen.fire) > 0.92
				_buttons.add_child(b)
			if spot == kind:
				_buttons.add_child(GamePanel.small_button("Rake the coals apart", func() -> void: kitchen.damp()))
			else:
				for e: Array in [["Low", 0.38], ["Medium", 0.6], ["High", 0.85]]:
					var b := GamePanel.small_button(e[0], func() -> void:
						kitchen.stove_dial = e[1]
						game.sound(&"place")
						refresh())
					b.disabled = is_equal_approx(kitchen.stove_dial, e[1])
					_buttons.add_child(b)
	_buttons.add_child(GamePanel.small_button("Preparation table", func() -> void: ui.open_prep()))
	for other: String in TITLES:
		if other != spot and kitchen.has_station(other):
			var b := GamePanel.small_button(TITLES[other], func() -> void: ui.open_station(other))
			b.modulate = Color(0.8, 0.8, 0.8)
			_buttons.add_child(b)
	_show_guide()


func _on_ingredient(slot: ItemSlot, _button: int, _shift: bool, inv: Inventory) -> void:
	var s := slot.stack
	if s not in inv.stacks:
		return
	if kind == "board":
		if chopping.accepts(s):
			chopping.add(inv.take(s, 1), inv)
			game.sound(&"place")
	elif vessel.accepts(s):
		vessel.add(inv.take(s, 1))
		game.sound(&"splash" if kind == "pot" else (&"sizzle" if kind in ["pan", "grill"] and kitchen.heat_of(spot) > 0.1 else &"place"))
	refresh()


func _show_guide() -> void:
	GamePanel.clear(_guide)
	if kind == "board":
		_guide.add_child(UiKit.label("Clean cuts cook evenly and raise the quality of the dish.", 20, UiKit.DIM))
		(_guide.get_child(0) as Label).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		return
	if not vessel.contents.is_empty():
		var names := vessel.contents.map(func(s: ItemStack) -> String: return "%d x %s" % [s.count, s.title().to_lower()])
		_wrap("In it: " + ", ".join(names), UiKit.BONE)
	var now := vessel.recipe()
	if spot != kind and kitchen.stove_fuel <= 0.0:
		_wrap("The stove is cold. Put wood or coal in.", UiKit.GOLD)
	if now:
		_wrap("This is becoming: %s" % (now.title if game.known.has(now.id) else "something new"), UiKit.MOSS)
	var known: Array[RecipeDef] = []
	for r in Recipes.for_vessel(StringName(kind)):
		if game.known.has(r.id):
			known.append(r)
	if pinned == null or pinned not in known:
		pinned = known[0] if not known.is_empty() else null
	if pinned == null:
		return
	var pick := OptionButton.new()
	pick.focus_mode = Control.FOCUS_NONE
	for r in known:
		pick.add_item(r.title)
	pick.selected = known.find(pinned)
	pick.item_selected.connect(func(i: int) -> void:
		pinned = known[i]
		_show_guide())
	_guide.add_child(pick)
	var m := pinned.match_contents(vessel.contents)
	for i in pinned.need.size():
		var done: bool = m.met[i] >= int(pinned.need[i].n)
		_wrap("%s %s" % ["+" if done else "-", RecipeDef.part_text(pinned.need[i])], UiKit.MOSS if done else UiKit.BONE)
	for i in pinned.extra.size():
		_wrap("%s better with %s" % ["+" if m.extras[i] else "  ", RecipeDef.part_text(pinned.extra[i])], UiKit.MOSS if m.extras[i] else UiKit.DIM)


func _wrap(t: String, c: Color) -> void:
	var l := UiKit.label(t, 20, c)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 380
	_guide.add_child(l)


func _serve() -> void:
	var res := kitchen.serve(spot)
	if res.get("kept", false):
		game.world.hud.toast(res.notes[0])
		return
	game.sound(&"place")
	_show_result(res)
	refresh()


func _show_result(res: Dictionary) -> void:
	if _result:
		_result.queue_free()
	var p := PanelContainer.new()
	p.set_anchors_and_offsets_preset(PRESET_CENTER)
	p.grow_horizontal = GROW_DIRECTION_BOTH
	p.grow_vertical = GROW_DIRECTION_BOTH
	p.mouse_filter = MOUSE_FILTER_IGNORE
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	p.add_child(v)
	var s: ItemStack = res.stack
	if s:
		var t := TextureRect.new()
		t.texture = Items.icon(s.id)
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		t.custom_minimum_size = Vector2(380, 170)
		v.add_child(t)
		for l: Array in [["%s x%d" % [s.title(), s.count], 30, UiKit.GOLD], ["%s quality, worth %d each" % [ItemStack.TIERS[s.tier()], roundi(s.unit_value())], 23, ItemStack.TIER_COLORS[s.tier()]]]:
			var lab := UiKit.label(l[0], l[1], l[2], l[1] == 30)
			lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			v.add_child(lab)
	for n: String in res.notes:
		var lab := UiKit.label(n, 20, UiKit.DIM)
		lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(lab)
	add_child(p)
	_result = p
	var tw := p.create_tween()
	tw.tween_interval(3.6)
	tw.tween_property(p, "modulate:a", 0.0, 0.7)
	tw.tween_callback(p.queue_free)


func _chopped(s: ItemStack) -> void:
	var title := s.title()
	var q := s.prep_quality
	if game.shop.pantry.add(s) == 0:
		game.pack.add(s)
	ui.notice("%s, %s cuts" % [title, "clean" if q > 0.8 else ("fair" if q > 0.5 else "rough")], s.id)
	refresh()


## Point on the horizontal plane at height y (shop coordinates) under the mouse.
func _mouse_at(y: float) -> Vector3:
	var m := get_viewport().get_mouse_position()
	var from := kitchen.to_local(_cam.project_ray_origin(m))
	var dir := kitchen.global_basis.inverse() * _cam.project_ray_normal(m)
	return from + dir * ((y - from.y) / minf(dir.y, -0.01))


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if kind == "board" and e.pressed:
			chopping.cut()
		elif kind in ["pot", "bowl"]:
			_stirring = e.pressed and not vessel.contents.is_empty()
			_last_angle = _angle()


func _angle() -> float:
	var at := kitchen.to_local(kitchen.stations[spot].global_position)
	var p := _mouse_at(at.y + (0.25 if kind == "pot" else 0.1)) - at
	return atan2(p.z, p.x)


func _process(delta: float) -> void:
	if kind == "board":
		chopping.aim(_mouse_at(Kitchen.TABLE.y).x, delta)
		_state.text = chopping.status()
		return
	if _stirring:
		var a := _angle()
		var d := clampf(angle_difference(_last_angle, a), -0.5, 0.5)
		_last_angle = a
		stir_by(d)
	_state.text = vessel.state_text()
	if _fire_bar:
		_fire_bar.value = kitchen.heat_of(spot)
		var want: RecipeDef = vessel.recipe() if vessel.recipe() else pinned
		_heat.want = want.heat if want else -1.0
		_heat.queue_redraw()
		_gauge.t = vessel.t if not vessel.contents.is_empty() else 0.0
		_gauge.turn = pinned != null and pinned.turn and kind in ["pan", "grill"]
		_gauge.turned = vessel.turned_at
		_gauge.queue_redraw()
	if _stir_bar:
		_stir_bar.value = vessel.settle if kind == "pot" else clampf(vessel.stirs / 6.0, 0.0, 1.0)
	var key := [vessel.count(), vessel.recipe(), kitchen.heat_of(spot) > 0.92, kitchen.stove_fuel > 0.0]
	if key != _key:
		_key = key
		refresh()


func stir_by(angle: float) -> void:
	kitchen.stir_angle += angle
	vessel.stir(absf(angle) / TAU)


class HeatMark extends Control:
	## Where the fire should be for this dish.
	var want := -1.0

	func _init() -> void:
		mouse_filter = MOUSE_FILTER_IGNORE

	func _draw() -> void:
		if want >= 0.0:
			for q: float in [want - 0.2, want + 0.2]:
				draw_rect(Rect2(clampf(q, 0.0, 1.0) * size.x - 1, -3, 2, size.y + 6), UiKit.BONE)


class CookGauge extends Control:
	## Cooking progress with the good range marked.
	var t := 0.0
	var turn := false
	var turned := -1.0

	func _init() -> void:
		custom_minimum_size = Vector2(380, 34)

	func _draw() -> void:
		var x := func(v: float) -> float: return size.x * clampf(v / 2.3, 0.0, 1.0)
		draw_rect(Rect2(0, 8, size.x, 18), Color(0.02, 0.02, 0.02, 0.75))
		draw_rect(Rect2(x.call(0.92), 8, x.call(1.4) - x.call(0.92), 18), Color(UiKit.MOSS, 0.75))
		draw_rect(Rect2(x.call(1.85), 8, size.x - x.call(1.85), 18), Color(UiKit.BLOOD, 0.75))
		if turn:
			draw_rect(Rect2(x.call(0.38), 8, x.call(0.62) - x.call(0.38), 18), Color(UiKit.TIDE, 0.6 if turned < 0.0 else 0.2))
		draw_rect(Rect2(0, 8, size.x, 18), Color(0.5, 0.43, 0.3, 0.6), false, 1.0)
		var p: float = x.call(t)
		draw_rect(Rect2(p - 2, 2, 4, 30), UiKit.BONE)
