class_name FurnishView
extends Control
## The shop from above with the ceiling lifted off: pick up furniture, turn it, set it down, buy more or put it away.

const CATS: Array[String] = ["Selling", "Storage", "Working", "Living", "Decoration"]
const GRID := 0.05

var ui: GameUi
var game: Gameplay
var inside: Furnishing
var cat := "Selling"
var kind := ""                     ## What is being placed.
var moving := {}                   ## The piece in the player's hands.
var selected := {}
var level := 0
var at := Vector2.ZERO
var turn := 0
var _cam := Camera3D.new()
var _look := Vector2.ZERO
var _size := 9.0
var _ghost: Node3D
var _ghost_mat := StandardMaterial3D.new()
var _pad := MeshInstance3D.new()
var _marks := Node3D.new()
var _list := VBoxContainer.new()
var _info := VBoxContainer.new()
var _state := UiKit.shadowed(UiKit.label("", 24, UiKit.BONE))
var _purse := UiKit.shadowed(UiKit.label("", 21, UiKit.GOLD))
var _why := ""
var _changed := false


func enter(u: GameUi) -> void:
	ui = u
	game = u.game
	inside = game.shop.furnishing
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	var p := game.shop.to_local(game.world.player.global_position)
	level = 1 if game.shop.layout.tier == 2 and p.y > 2.5 else 0
	var all := Rect2()
	for r: Rect2 in game.shop.layout.rooms_of(0).values():
		all = r if all.size == Vector2.ZERO else all.merge(r)
	_look = all.get_center() + Vector2(0, 0.9)
	_size = maxf(all.size.y + 3.6, all.size.x * 0.88)
	_cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	_cam.far = 60.0
	game.shop.add_child(_cam)
	for x: float in [-6.0, 0.0, 6.0]:   # The walls keep the sun out, so the plan brings its own light.
		var o := OmniLight3D.new()
		o.position = Vector3(x, x * 0.2, -1.5)
		o.omni_range = 16.0
		o.omni_attenuation = 0.4
		o.light_energy = 0.9
		o.light_specular = 0.0
		o.light_color = Color(1.0, 0.93, 0.82)
		_cam.add_child(o)
	game.shop.add_child(_marks)
	_cam.make_current()
	game.world.hud.visible = false
	_ghost_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ghost_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_pad.material_override = _ghost_mat.duplicate()
	_pad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_pad.visible = false
	game.shop.add_child(_pad)
	_build_ui()
	_draw_rooms()
	refresh()
	_aim_camera()


func leave() -> void:
	_drop()
	for n: Node in [_pad, _marks, _cam]:
		n.queue_free()
	game.world.hud.visible = true
	game.world.rig.camera.make_current()
	if _changed:   # Workers look for new ways once the furniture stays where it is.
		game.property.changed.emit()
	queue_free()


func keeps_key(_e: InputEvent) -> bool:
	return true


func _floor() -> float:
	return ShopLayout.F if level == 0 else Shop.UPPER


## The walls are cut open by the camera, so lines on the floor show where rooms end and where doors need room.
func _draw_rooms() -> void:
	for c in _marks.get_children():
		c.queue_free()
	for r: Rect2 in game.shop.layout.rooms_of(level).values():
		for e: Array in [[r.position, Vector2(r.end.x, r.position.y)], [Vector2(r.end.x, r.position.y), r.end], [r.end, Vector2(r.position.x, r.end.y)], [Vector2(r.position.x, r.end.y), r.position]]:
			var a: Vector2 = e[0]
			var b: Vector2 = e[1]
			_plate(Rect2(a.min(b) - Vector2(0.03, 0.03), (b - a).abs() + Vector2(0.06, 0.06)), Color(UiKit.GOLD, 0.75))
	for r in game.shop.layout.ways_of(level):
		_plate(r, Color(0.5, 0.7, 0.9, 0.22))


func _plate(r: Rect2, c: Color) -> void:
	var m := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = r.size
	m.mesh = pm
	var mat: StandardMaterial3D = _ghost_mat.duplicate()
	mat.albedo_color = c
	m.material_override = mat
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.position = Vector3(r.get_center().x, _floor() + 0.05, r.get_center().y)
	_marks.add_child(m)


func _build_ui() -> void:
	var left := PanelContainer.new()
	left.set_anchors_and_offsets_preset(PRESET_LEFT_WIDE, PRESET_MODE_MINSIZE, 24)
	add_child(left)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	left.add_child(v)
	v.add_child(UiKit.label("Inside your shop", 34, UiKit.GOLD, true))
	v.add_child(_purse)
	var row := HFlowContainer.new()
	row.custom_minimum_size.x = 460
	v.add_child(row)
	for c in CATS:
		row.add_child(GamePanel.small_button(c, func() -> void:
			cat = c
			_drop()
			refresh()))
	_list.add_theme_constant_override("separation", 8)
	var sc := GamePanel.scroll(_list, 400, 470)
	sc.size_flags_vertical = SIZE_EXPAND_FILL
	v.add_child(sc)
	if game.shop.layout.tier == 2:
		v.add_child(GamePanel.small_button("Look at the other floor", func() -> void:
			_drop()
			selected = {}
			level = 1 - level
			_draw_rooms()
			refresh(), 440))
	v.add_child(GamePanel.small_button("Build on: rooms, houses, workshops", func() -> void:
		ui.open_build(), 440))
	var right := PanelContainer.new()
	right.set_anchors_and_offsets_preset(PRESET_TOP_RIGHT, PRESET_MODE_MINSIZE, 28)
	right.grow_horizontal = GROW_DIRECTION_BEGIN
	add_child(right)
	_info.custom_minimum_size.x = 340
	_info.add_theme_constant_override("separation", 9)
	right.add_child(_info)
	var low := VBoxContainer.new()
	low.mouse_filter = MOUSE_FILTER_IGNORE
	_state.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	low.add_theme_constant_override("separation", 4)
	low.add_child(_state)
	var help := UiKit.shadowed(UiKit.label("Left click picks up and sets down.  R turns.  Right click lets go.\nW A S D and the wheel move the view.  Esc closes.", 19, UiKit.DIM))
	help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	low.add_child(help)
	var back := PanelContainer.new()
	back.set_anchors_and_offsets_preset(PRESET_CENTER_BOTTOM, PRESET_MODE_MINSIZE, 24)
	back.grow_horizontal = GROW_DIRECTION_BOTH
	back.grow_vertical = GROW_DIRECTION_BEGIN
	back.mouse_filter = MOUSE_FILTER_IGNORE
	low.custom_minimum_size.x = 620
	back.add_child(low)
	add_child(back)


func refresh() -> void:
	_purse.text = "%d coins   %d sawn planks" % [game.book.money, game.property.count(&"plank")]
	GamePanel.clear(_list)
	for k: String in Furnishing.kinds():
		var d: Dictionary = Furnishing.kinds()[k]
		var kept: int = inside.spare.get(k, 0)
		if d.cat != cat or (not d.has("coins") and kept == 0):
			continue
		var why := inside.problem(k)
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 10)
		var t := VBoxContainer.new()
		t.size_flags_horizontal = SIZE_EXPAND_FILL
		t.add_child(UiKit.label(d.title, 23, UiKit.GOLD if why == "" else UiKit.DIM))
		var cost := inside.price(k)
		var price_text := "%d waiting to be set up" % kept if kept > 0 else "%d coins%s" % [cost.coins, ", %d sawn planks" % cost.planks if cost.planks > 0 else ""]
		for line: Array in [[d.text, UiKit.BONE], [price_text, UiKit.MOSS if why == "" else Color(0.88, 0.52, 0.3)]]:
			var l := UiKit.label(line[0], 18, line[1])
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			l.custom_minimum_size.x = 290
			t.add_child(l)
		h.add_child(t)
		var b := GamePanel.small_button("Set up" if why == "" else why, func() -> void: choose(k), 125)
		b.disabled = why != ""
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		h.add_child(b)
		_list.add_child(h)
	_show_info()


func _line(t: String, px := 20, c := UiKit.BONE) -> void:
	var l := UiKit.label(t, px, c, px > 25)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 340
	_info.add_child(l)


func _show_info() -> void:
	GamePanel.clear(_info)
	var show := moving if not moving.is_empty() else selected
	if not show.is_empty():
		var d: Dictionary = Furnishing.kinds()[show.kind]
		_line(d.title, 28, UiKit.GOLD)
		_line(d.text)
		if moving.is_empty():
			_info.add_child(GamePanel.small_button("Move or turn it", func() -> void: take_up(selected), 340))
			var why := inside.keep_reason(selected)
			var b := GamePanel.small_button("Put it away" if why == "" else why, put_away, 340)
			b.disabled = why != ""
			_info.add_child(b)
			if d.has("sells"):
				_line("Goods on it go to the storeroom.", 18, UiKit.DIM)
	elif kind != "":
		_line(Furnishing.kinds()[kind].title, 28, UiKit.GOLD)
		_line(Furnishing.kinds()[kind].text)
	else:
		_line("%d pieces, %d for goods" % [inside.pieces.size(), game.shop.fixtures.size()], 22, UiKit.GOLD)
		_line("Click a piece to move it. Blue ground stays clear, so that people get through the doors.")
		var waiting := 0
		for k in inside.spare:
			waiting += inside.spare[k]
		if waiting > 0:
			_line("%d pieces wait to be set up." % waiting, 19, UiKit.MOSS)


# ---------------------------------------------------------------- hands

func choose(k: String) -> void:
	_drop()
	selected = {}
	kind = k
	turn = 0
	_make_ghost(k)
	_show_info()


func take_up(p: Dictionary) -> void:
	_drop()
	moving = p
	selected = {}
	kind = p.kind
	turn = int(p.turn)
	at = Vector2(p.x, p.z)
	_make_ghost(p.kind)
	_show_info()


func put_away() -> void:
	if inside.put_away(selected):
		selected = {}
		_rebuild()


func _rebuild() -> void:
	_changed = true
	game.shop.rebuild()
	game.sound(&"place", game.shop.to_global(Vector3(at.x, 0.5, at.y)))
	refresh()


func _make_ghost(k: String) -> void:
	var d: Dictionary = Furnishing.kinds()[k]
	var path := "res://assets/models/shop/%s.glb" % d.model if d.has("model") else ModelSpawner.path_of(StringName(d.town))
	_ghost = (load(path) as PackedScene).instantiate()
	for mi: MeshInstance3D in _ghost.find_children("*", "MeshInstance3D", true, false):
		mi.material_override = _ghost_mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	game.shop.add_child(_ghost)
	var s := Furnishing.size_of(k)
	var pm := PlaneMesh.new()
	pm.size = Vector2(s.x, s.z)
	_pad.mesh = pm
	_pad.visible = true


func _drop() -> void:
	if _ghost:
		_ghost.queue_free()
		_ghost = null
	moving = {}
	kind = ""
	_pad.visible = false


func set_down() -> bool:
	_check()
	if _why != "":
		game.world.hud.toast(_why)
		_state.text = _why
		return false
	if not moving.is_empty():
		var p := moving
		if inside.move(p, at, turn, level) != "":
			return false
		_drop()
		selected = p
	else:
		if inside.add(kind, at, turn, level) != "":
			return false
		if inside.problem(kind) != "":
			_drop()
	_rebuild()
	return true


func _candidate() -> Dictionary:
	return {id = moving.get("id", ""), kind = kind, x = at.x, z = at.y, turn = turn, floor = level}


func _check() -> void:
	_why = inside.problem(kind) if moving.is_empty() else ""
	if _why == "":
		_why = inside.blocked(_candidate())


func _point(m: Vector2) -> Vector2:
	var l := game.shop.to_local(_cam.project_ray_origin(m))
	return Vector2(l.x, l.z)


func _pick(p: Vector2) -> Dictionary:
	var best := {}
	for q in inside.pieces:   # Things that stand on a rug are picked before the rug.
		if int(q.floor) == level and Furnishing.rect(q).grow(0.05).has_point(p) and (best.is_empty() or Furnishing.kinds()[best.kind].has("flat")):
			best = q
	return best


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed:
		match e.button_index:
			MOUSE_BUTTON_LEFT:
				if kind != "":
					set_down()
				else:
					var hit := _pick(_point(e.position))
					if not hit.is_empty() and not selected.is_empty() and hit.id == selected.id:
						take_up(hit)
					else:
						selected = hit
						_show_info()
			MOUSE_BUTTON_RIGHT:
				_drop()
				selected = {}
				_show_info()
			MOUSE_BUTTON_WHEEL_UP:
				_size = maxf(_size * 0.9, 4.0)
			MOUSE_BUTTON_WHEEL_DOWN:
				_size = minf(_size * 1.1, 20.0)


func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("interact_alt") and kind != "":
		turn = (turn + 1) % 4
		get_viewport().set_input_as_handled()


## Straight down, with everything above head height cut away.
func _aim_camera() -> void:
	_cam.size = _size
	var head := _floor() + (1.95 if level == 0 else 2.2)
	_cam.near = 0.05
	_cam.position = Vector3(_look.x - _size * 0.2, head, _look.y)
	_cam.rotation = Vector3(-PI / 2, 0, 0)


func _process(delta: float) -> void:
	_look += Input.get_vector("move_left", "move_right", "move_forward", "move_back") * delta * _size * 0.8
	_look = _look.clamp(Vector2(-10, -10), Vector2(8, 6))
	_aim_camera()
	if kind == "":
		_state.text = "" if selected.is_empty() else "Click it again to pick it up"
		_state.add_theme_color_override("font_color", UiKit.BONE)
		return
	if DisplayServer.get_name() != "headless" and not game.has_meta("fixed_ghost"):
		at = _snapped(_point(get_viewport().get_mouse_position()))
	_update_ghost()


## Close to a wall a piece slides up against it.
func _snapped(p: Vector2) -> Vector2:
	p = (p / GRID).round() * GRID
	var half := Furnishing.rect({kind = kind, x = 0.0, z = 0.0, turn = turn}).size * 0.5
	for r: Rect2 in game.shop.layout.rooms_of(level).values():
		if r.grow(0.3).has_point(p):
			for axis in 2:
				if absf(p[axis] - half[axis] - r.position[axis]) < 0.22:
					p[axis] = r.position[axis] + half[axis] + 0.01
				elif absf(p[axis] + half[axis] - r.end[axis]) < 0.22:
					p[axis] = r.end[axis] - half[axis] - 0.01
	return p


func _update_ghost() -> void:
	var here := Vector3(at.x, _floor() + 0.02, at.y)
	_ghost.position = here
	_ghost.rotation.y = turn * PI / 2
	_pad.position = here + Vector3(0, 0.05, 0)
	_pad.rotation.y = turn * PI / 2
	_check()
	_ghost_mat.albedo_color = BuildView.GOOD if _why == "" else BuildView.BAD
	(_pad.material_override as StandardMaterial3D).albedo_color = Color(_ghost_mat.albedo_color, 0.35)
	_state.text = _why if _why != "" else "Click to set it down"
	_state.add_theme_color_override("font_color", UiKit.MOSS if _why == "" else Color(0.95, 0.45, 0.3))
