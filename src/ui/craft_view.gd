class_name CraftView
extends WorkView
## Work at anvil, saw, hide beam, loom, workbench and hand mill. Rules are in HandWork, goods in Workplace.

const HELP := {
	forge = "Hold the right button to heat the iron. Click when the marker is in the middle, while it still glows.",
	strike = "Click when the marker is in the middle.",
	drag = "Hold the left button and draw the blade from side to side in long, even strokes.",
	turn = "Hold the left button and turn the stone in steady circles.",
	beat = "Click when the shuttle reaches the lit side. Then the other side.",
}

var place: Workplace
var craft: CraftDef
var hands: HandWork
var _taken: Array[ItemStack] = []
var _q := 0.0                      ## Quality of the material in work.
var _gauge := WorkGauge.new()
var _facts := VBoxContainer.new()
var _bar: ProgressBar
var _tool: Node3D
var _piece: Node3D
var _made_shown := false
var _open_work := false            ## Something begun and not yet handed over.
var _down := false
var _hot := false
var _last_x := 0.0
var _last_angle := 0.0
var _stroke := 0.0                  ## Way since the last sound.
var _travel := 0.0
var _swing := 0.0
var _at := Transform3D.IDENTITY
var _glow := OmniLight3D.new()


func enter(u: GameUi, id: String) -> void:
	place = u.game.production.works[id]
	var d := place.def
	var s := u.game.sites
	frame(u, d.title, HELP[d.mode], s.point(d.place, WorkSites._vec(d.eye)), s.point(d.place, WorkSites._vec(d.target)))
	_at = s.frame(d.place) * Transform3D(Basis.IDENTITY, WorkSites._vec(d.work_at))
	side.add_child(_facts)
	side.add_child(_gauge)
	_bar = GamePanel.bar(0.0, UiKit.MOSS, 390)
	side.add_child(_bar)
	var tool: StringName = {smithy = &"hammer", workshop = &"hammer", bench = &"hammer", tannery = &"scraper", weaver = &"shuttle"}.get(id, &"")
	if tool != &"":
		_tool = LabBench.model(tool)
		game.add_child(_tool)
	_glow.light_color = Color(1.0, 0.42, 0.12)
	_glow.omni_range = 1.6
	_glow.light_energy = 0.0
	game.add_child(_glow)
	_glow.global_position = _at.origin + Vector3(0, 0.12, 0)
	refresh()
	_move_tool(0.0)


func leave() -> void:
	if _open_work and hands.is_done():
		_finish()
	elif _open_work:   # Unfinished work gives the material back.
		_give_back()
	for n: Node3D in [_tool, _piece, _glow]:
		if n:
			n.queue_free()
	if game.sites.saw:
		game.sites.saw.position.y = game.sites.point("sawmill", Vector3(0.6, 0.42, -0.1)).y
	super()


func _give_back() -> void:
	for s in _taken:
		hand_over(s, place.input)
	_taken.clear()


## Material from the supplies, the rack and the pack.
func sources() -> Array[Inventory]:
	return place.stores() + ([game.pack] as Array[Inventory])


func begin(c: CraftDef) -> bool:
	if hands and not hands.is_done():
		return false
	var before := {}
	for inv in sources():
		before[inv] = inv.stacks.map(func(s: ItemStack) -> ItemStack: return s.copy())
	if not place.missing(c, sources()).is_empty() or not place.burn_fuel():
		return false
	_q = place.consume(c, sources())
	_taken = _difference(before)   # Handed back when the work is left unfinished.
	craft = c
	hands = HandWork.start(place.def.mode, c.work)
	_made_shown = false
	_open_work = true
	_show_piece(StringName(_taken[0].id) if not _taken.is_empty() else c.id)
	refresh()
	return true


static func _difference(before: Dictionary) -> Array[ItemStack]:
	var out: Array[ItemStack] = []
	for inv: Inventory in before:
		var had := {}
		for s: ItemStack in before[inv]:
			had[s.id] = had.get(s.id, 0) + s.count
			had[String(s.id) + "q"] = s.quality
		for id: Variant in had:
			if id is StringName and had[id] > inv.count(id):
				out.append(ItemStack.make(id, had[id] - inv.count(id), had[String(id) + "q"]))
	return out


func _show_piece(id: StringName) -> void:
	if _piece:
		_piece.queue_free()
	_piece = Items.model(id)
	var box := ShelfFixture.size_of(id)
	var room: float = {sawmill = 2.2, mill = 0.3, tannery = 1.0, weaver = 0.8}.get(place.id, 0.5)
	_piece.scale = Vector3.ONE * minf(1.0, room / maxf(maxf(box.x, box.z), 0.01))
	game.add_child(_piece)
	_piece.global_transform = _at * Transform3D(Basis(Vector3.UP, PI * 0.5 if place.id == "sawmill" and box.x > box.z else 0.0).scaled(_piece.scale), Vector3(0, 0.62 if place.id == "mill" else (0.45 if place.id == "sawmill" else (0.86 if place.id == "tannery" else 0.0)), 0))


func refresh() -> void:
	GamePanel.clear(strip)
	GamePanel.clear(_facts)
	GamePanel.clear(buttons)
	for c in WorksData.crafts_of(place.id):
		var open := place.knows(c)
		var sl := ItemSlot.new(ItemStack.make(c.id, c.makes, 0.4))
		var short := place.missing(c, sources())
		sl.dimmed = not open or not short.is_empty()
		sl.selected = c == craft
		sl.tooltip_text = "%s\n%s\n%s" % [c.title(), c.parts_text(), "" if open else "Needs level %d" % c.level]
		sl.clicked.connect(func(_s: ItemSlot, _b: int, _shift: bool) -> void: _pick(c))
		strip.add_child(sl)
	if craft == null:
		craft = place.available()[0]
	line(_facts, craft.title(), UiKit.GOLD, 27)
	if hands and not hands.is_done():
		line(_facts, "In work", UiKit.MOSS)
	else:
		for p in craft.parts:
			var n := Workplace.count_part(p, sources())
			line(_facts, "%s %s   (%d here)" % ["+" if n >= int(p.n) else "-", RecipeDef.part_text(p), n], UiKit.MOSS if n >= int(p.n) else UiKit.BONE)
		if place.def.has("fuel") and not place.burn_fuel(false):
			line(_facts, "- firewood or coal in the supplies", UiKit.BONE)
		if not place.knows(craft):
			line(_facts, "Needs level %d of the %s" % [craft.level, String(place.def.title).to_lower()], UiKit.DIM)
	line(_facts, "\"%s\"" % craft.hint, UiKit.DIM)
	var go := GamePanel.small_button("Begin: %s" % craft.title().to_lower(), func() -> void:
		if not begin(craft):
			game.world.hud.toast("Something is missing."), 260)
	go.disabled = (hands != null and not hands.is_done()) or not place.knows(craft) or not place.missing(craft, sources()).is_empty() or not place.burn_fuel(false)
	buttons.add_child(go)
	if not place.shared():
		buttons.add_child(GamePanel.small_button("Orders and people", func() -> void: ui.open_works(place.id)))


func _pick(c: CraftDef) -> void:
	if hands and not hands.is_done():
		return
	craft = c
	refresh()


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton:
		if e.button_index == MOUSE_BUTTON_LEFT:
			_down = e.pressed
			_last_x = e.position.x
			_last_angle = _angle(e.position)
			if e.pressed and hands and not hands.is_done() and hands.mode in ["strike", "forge", "beat"]:
				strike()
		elif e.button_index == MOUSE_BUTTON_RIGHT:
			_hot = e.pressed


func _angle(p: Vector2) -> float:
	return (p - on_screen(_at.origin + Vector3(0, 0.6 if place.id == "mill" else 0.0, 0))).angle()


func strike() -> void:
	var q := hands.hit()
	_swing = 1.0
	game.sound({smithy = &"anvil", weaver = &"loom"}.get(place.id, &"hammer"), _at.origin, linear_to_db(0.5 + q))
	if q > 0.5 and place.id == "smithy":
		_spark()


## One stroke of the saw, scraper or stone for every bit of way the hand makes.
func _rub(way: float) -> void:
	_stroke += way
	if _stroke >= 1.0:
		_stroke = 0.0
		game.sound({sawmill = &"saw", mill = &"millstone"}.get(place.id, &"scrape"), _at.origin, -3.0)


func _spark() -> void:
	var s := Effects.sparks()
	s.one_shot = true
	game.add_child(s)
	s.global_position = _at.origin + Vector3(0, 0.04, 0)
	get_tree().create_timer(2.0).timeout.connect(s.queue_free)


func _process(delta: float) -> void:
	if hands and not hands.is_done():
		hands.advance(delta)
		if _hot and hands.mode == "forge":
			hands.reheat(delta)
		if _down:
			var m := get_viewport().get_mouse_position()
			if hands.mode == "drag":
				var d := (m.x - _last_x) / size.y
				_last_x = m.x
				hands.move(d, delta)
				_travel += d
				_rub(absf(d) / 0.22)
			elif hands.mode == "turn":
				var a := _angle(m)
				var d := clampf(angle_difference(_last_angle, a), -0.7, 0.7)
				_last_angle = a
				hands.move(d / TAU, delta)
				_travel += d
				_rub(absf(d) / 2.4)
		if hands.progress > 0.6 and not _made_shown:
			_made_shown = true
			_show_piece(craft.id)
	if _open_work and hands.is_done():   # The last hit can also come from a click between two frames.
		_finish()
	_gauge.hands = hands
	_gauge.queue_redraw()
	_bar.value = hands.progress if hands else 0.0
	_move_tool(delta)


func _finish() -> void:
	var q := place.finish_quality(_q, hands.score())
	var s := ItemStack.make(craft.id, craft.makes, q)
	var shown := s.copy()
	_taken.clear()
	_open_work = false
	place.made += s.count
	hand_over(s, place.output)
	var score := hands.score()
	var notes := PackedStringArray(["Clean work." if score > 0.8 else ("Decent work." if score > 0.5 else "Rough work. Watch the rhythm.")])
	game.sound(&"bell")
	show_result(shown, notes)
	refresh()


func _move_tool(delta: float) -> void:
	_swing = move_toward(_swing, 0.0, delta * 5.0)
	var live := hands != null and not hands.is_done()
	match place.id:
		"smithy", "workshop", "bench":
			var lift := 0.05 + (0.2 * absf(cos(hands.phase * 0.5)) if live else 0.16)
			lift = lerpf(lift, 0.01, _swing)
			_tool.global_transform = _at * Transform3D(Basis(Vector3.UP, -0.9) * Basis(Vector3.BACK, 0.45 * (1.0 - _swing)), Vector3(0.0, 0.03 + lift, 0.0))
			var h := hands.heat if live and hands.mode == "forge" else 0.0
			_glow.light_energy = h * 2.2
			if _piece and place.id == "smithy":
				for mi: MeshInstance3D in _piece.find_children("*", "MeshInstance3D", true, false):
					if mi.material_overlay == null:
						var m := StandardMaterial3D.new()
						m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
						m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
						mi.material_overlay = m
					(mi.material_overlay as StandardMaterial3D).albedo_color = Color(1.0, 0.3 + 0.45 * h, 0.06 + 0.3 * h * h, clampf(h * 1.1, 0.0, 0.9))
		"tannery":
			_tool.global_transform = _at * Transform3D(Basis(Vector3.RIGHT, -0.7), Vector3(clampf(sin(_travel * 3.0) * 0.12, -0.2, 0.2), 0.92, 0.1 + 0.16 * cos(_travel * 3.0)))
		"weaver":
			_tool.global_transform = _at * Transform3D(Basis.IDENTITY, Vector3((hands.marker() - 0.5) * -0.8 if live else 0.0, 0.06, 0.0))
		"sawmill":
			game.sites.saw.position.y = game.sites.point("sawmill", Vector3(0.6, 0.42, -0.1)).y + sin(_travel * 5.0) * 0.14
			if _piece and live:
				_piece.global_position = _at * Vector3(0, 0.45, 0.7 - hands.progress * 1.4)
		"mill":
			var stone: Node3D = game.sites.quern.find_child("stone*", true, false)
			if stone:
				stone.rotation.y = -_travel


class WorkGauge extends Control:
	## Timing marker, pace needle or heat, whatever the work needs.
	var hands: HandWork

	func _init() -> void:
		custom_minimum_size = Vector2(390, 62)

	func _draw() -> void:
		var r := Rect2(0, 10, size.x, 20)
		draw_rect(r, Color(0.02, 0.02, 0.02, 0.75))
		if hands:
			var x := 0.0
			if hands.mode in ["drag", "turn"]:
				draw_rect(Rect2(size.x * 0.36, 10, size.x * 0.28, 20), Color(UiKit.MOSS, 0.75))
				x = clampf(hands.pace * 0.5, 0.0, 1.0)
			elif hands.mode == "beat":
				draw_rect(Rect2(size.x * 0.82 if hands.side > 0.0 else 0.0, 10, size.x * 0.18, 20), Color(UiKit.GOLD, 0.75))
				x = hands.marker()
			else:
				draw_rect(Rect2(size.x * 0.39, 10, size.x * 0.22, 20), Color(UiKit.MOSS, 0.75))
				x = hands.marker()
			draw_rect(Rect2(x * size.x - 2, 4, 5, 32), UiKit.BONE)
			if hands.mode == "forge":
				draw_rect(Rect2(0, 46, size.x, 12), Color(0.02, 0.02, 0.02, 0.75))
				draw_rect(Rect2(0, 46, size.x * hands.heat, 12), Color(0.35, 0.08, 0.04).lerp(Color(1.0, 0.72, 0.3), hands.heat))
				draw_line(Vector2(size.x * 0.45, 44), Vector2(size.x * 0.45, 60), UiKit.BONE, 2.0)
		draw_rect(r, Color(0.5, 0.43, 0.3, 0.6), false, 1.0)
