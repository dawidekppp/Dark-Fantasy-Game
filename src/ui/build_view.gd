class_name BuildView
extends Control
## Planning from above: choose a building, move it with the mouse, turn it, set it down. A click on something that
## stands there offers to move it, turn it or take it down.

const CATS: Array[String] = ["Shop", "Production", "Storage and homes", "Trade", "Decoration"]
const GOOD := Color(0.35, 0.9, 0.4, 0.42)
const BAD := Color(0.95, 0.25, 0.15, 0.45)

var ui: GameUi
var game: Gameplay
var prop: Property
var cat := "Production"
var kind := ""                     ## What is being placed.
var moving: Structure
var selected: Structure
var at := Vector2.ZERO
var yaw := 0.0
var _cam := Camera3D.new()
var _look := Vector2.ZERO
var _turn := 0.0
var _high := 34.0
var _ghost: Node3D
var _ghost_mat := StandardMaterial3D.new()
var _pad := MeshInstance3D.new()
var _ring := MeshInstance3D.new()
var _tabs := HBoxContainer.new()
var _list := VBoxContainer.new()
var _info := VBoxContainer.new()
var _state := UiKit.shadowed(UiKit.label("", 24, UiKit.BONE))
var _purse := UiKit.shadowed(UiKit.label("", 21, UiKit.GOLD))
var _why := ""


func enter(u: GameUi) -> void:
	ui = u
	game = u.game
	prop = game.property
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	var p := game.world.player.global_position
	_look = Vector2(p.x, p.z).lerp(Vector2(0, -8), 0.6)
	_turn = 0.0
	_cam.fov = 50.0
	_cam.far = 9000.0
	game.add_child(_cam)
	_cam.global_transform = game.world.rig.camera.global_transform
	_cam.make_current()
	game.world.hud.visible = false
	_ghost_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ghost_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var pad_mat: StandardMaterial3D = _ghost_mat.duplicate()
	_pad.material_override = pad_mat
	_pad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_pad.visible = false
	game.add_child(_pad)
	game.add_child(_ring)
	_draw_ring()
	_build_ui()
	prop.changed.connect(refresh)
	refresh()


func leave() -> void:
	prop.changed.disconnect(refresh)
	_drop_ghost()
	for n: Node in [_pad, _ring, _cam]:
		n.queue_free()
	if moving:
		moving.visible = true
	game.world.hud.visible = true
	game.world.rig.camera.make_current()
	queue_free()


func keeps_key(_e: InputEvent) -> bool:
	return true


## The edge of the land the player may use.
func _draw_ring() -> void:
	var im := ImmediateMesh.new()
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var c := Property.CENTRE + Vector2(game.world.data.settlement.x, game.world.data.settlement.z)
	for i in 161:
		var d := Vector2.from_angle(TAU * i / 160.0)
		for r: float in [Property.LAND[prop.land], Property.LAND[prop.land] + 0.35]:
			var p := c + d * r
			im.surface_add_vertex(Vector3(p.x, game.world.data.height_at(p.x, p.y) + 0.25, p.y))
	im.surface_end()
	_ring.mesh = im
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(UiKit.GOLD, 0.8)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	_ring.material_override = m
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _build_ui() -> void:
	var left := PanelContainer.new()
	left.set_anchors_and_offsets_preset(PRESET_LEFT_WIDE, PRESET_MODE_MINSIZE, 24)
	add_child(left)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	left.add_child(v)
	v.add_child(UiKit.label("Your land", 34, UiKit.GOLD, true))
	v.add_child(_purse)
	var flow := HFlowContainer.new()
	flow.custom_minimum_size.x = 520
	v.add_child(flow)
	for c in CATS:
		var b := GamePanel.small_button(c, func() -> void:
			cat = c
			_drop_ghost()
			refresh())
		b.name = c
		flow.add_child(b)
	_tabs.queue_free()
	_list.add_theme_constant_override("separation", 8)
	var sc := GamePanel.scroll(_list, 400, 520)
	sc.size_flags_vertical = SIZE_EXPAND_FILL
	v.add_child(sc)
	var right := PanelContainer.new()
	right.set_anchors_and_offsets_preset(PRESET_TOP_RIGHT, PRESET_MODE_MINSIZE, 28)
	right.grow_horizontal = GROW_DIRECTION_BEGIN
	add_child(right)
	_info.custom_minimum_size.x = 380
	_info.add_theme_constant_override("separation", 9)
	right.add_child(_info)
	var low := VBoxContainer.new()
	low.set_anchors_and_offsets_preset(PRESET_CENTER_BOTTOM, PRESET_MODE_MINSIZE, 30)
	low.grow_horizontal = GROW_DIRECTION_BOTH
	low.grow_vertical = GROW_DIRECTION_BEGIN
	_state.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	low.add_child(_state)
	var help := UiKit.shadowed(UiKit.label("Left click sets down or selects.  R turns.  Right click lets go.\nW A S D and the wheel move the view, Q and E turn it.  Esc closes.", 19, UiKit.DIM))
	help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	low.add_child(help)
	low.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(low)


static func cost_text(p: Property, d: Dictionary) -> String:
	var parts := PackedStringArray(["%d coins" % int(d.coins)])
	for k: String in d.goods:
		parts.append("%d/%d %s" % [mini(p.count(StringName(k)), int(d.goods[k])), int(d.goods[k]), Items.of(StringName(k)).title.to_lower()])
	return ", ".join(parts)


func refresh() -> void:
	_purse.text = "%d coins   %d logs, %d planks, %d nails, %d clay in reach" % [game.book.money, prop.count(&"log"), prop.count(&"plank"), prop.count(&"nails"), prop.count(&"clay")]
	GamePanel.clear(_list)
	for k: String in Property.catalogue():
		var d: Dictionary = Property.catalogue()[k]
		if d.cat != cat:
			continue
		var why := prop.problem(k)
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 10)
		var t := VBoxContainer.new()
		t.size_flags_horizontal = SIZE_EXPAND_FILL
		t.add_child(UiKit.label(d.title, 23, UiKit.GOLD if why == "" else UiKit.DIM))
		for line: Array in [[d.text, UiKit.BONE], [cost_text(prop, d), UiKit.MOSS if why == "" else Color(0.88, 0.52, 0.3)]]:
			var l := UiKit.label(line[0], 18, line[1])
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			l.custom_minimum_size.x = 350
			t.add_child(l)
		h.add_child(t)
		var b := GamePanel.small_button("Place" if why == "" else why, func() -> void: choose(k), 130)
		b.disabled = why != ""
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		h.add_child(b)
		_list.add_child(h)
	if cat == "Shop":
		_list.add_child(UiKit.label("Inside the shop", 23, UiKit.GOLD))
		_list.add_child(GamePanel.small_button("Move, buy and put away furniture", ui.open_furnish, 400))
	_list.add_child(UiKit.label("Clear more land", 23, UiKit.GOLD))
	var no := prop.land_problem()
	var grow := GamePanel.small_button("Extend the edge to %d m for %d coins" % [Property.LAND[prop.land + 1], Property.LAND_COST[prop.land + 1]] if no == "" else no, func() -> void:
		if prop.buy_land():
			game.sound(&"coins")
			_draw_ring()
		refresh(), 400)
	grow.disabled = no != ""
	_list.add_child(grow)
	_show_info()


func _line(t: String, px := 20, c := UiKit.BONE) -> void:
	var l := UiKit.label(t, px, c, px > 25)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 380
	_info.add_child(l)


func _show_info() -> void:
	GamePanel.clear(_info)
	if selected and is_instance_valid(selected):
		var s := selected
		_line(s.def.title, 28, UiKit.GOLD)
		_line(s.def.text)
		if not s.is_finished():
			_line("Building site, %d%% done. Go there and hold %s to work on it, or hire a builder." % [int(s.done * 100), Settings.key_name("interact")], 20, UiKit.MOSS)
		if s.def.has("works") and s.is_finished():
			_info.add_child(GamePanel.small_button("Orders, people, improvements", func() -> void: ui.open_works(s.def.works), 380))
		if not s.def.has("shop") and not s.def.has("room"):
			if s.can_grow():
				_line("Level %d of %d" % [s.level, Structure.LEVELS], 21, UiKit.GOLD)
				if s.level < Structure.LEVELS:
					_line("%s. Costs %d coins, %s." % [s.grow_text(), s.grow_cost(), ", ".join(Structure.NEEDS[s.level + 1].keys().map(func(k: String) -> String: return "%d x %s" % [Structure.NEEDS[s.level + 1][k], Items.of(StringName(k)).title.to_lower()]))], 19, UiKit.DIM)
					var no := s.grow_problem()
					var g := GamePanel.small_button("Improve it" if no == "" else no, func() -> void:
						s.grow()
						refresh(), 380)
					g.disabled = no != ""
					_info.add_child(g)
			_info.add_child(GamePanel.small_button("Move or turn it", func() -> void: _start_move(s), 380))
		var why := prop.keep_reason(s)
		var back := prop.refund(s)
		var goods := ", ".join(back.goods.keys().map(func(k: String) -> String: return "%d %s" % [back.goods[k], Items.of(StringName(k)).title.to_lower()]))
		var b := GamePanel.small_button("Take it down" if why == "" else why, func() -> void:
			if prop.tear_down(s):
				selected = null
				game.sound(&"crate")
			refresh(), 380)
		b.disabled = why != ""
		_info.add_child(b)
		if why == "":
			_line("You get back %d coins%s." % [back.coins, "" if goods == "" else " and " + goods], 18, UiKit.DIM)
	elif kind != "":
		var d: Dictionary = Property.catalogue()[kind]
		_line(d.title, 28, UiKit.GOLD)
		_line(d.text)
		_line(cost_text(prop, d), 19, UiKit.MOSS)
		_line("Once it is marked out, hold %s at the site to build it." % Settings.key_name("interact"), 19, UiKit.DIM)
	else:
		_line("%d buildings, %d beds, charm %d%%" % [prop.built_count(), prop.beds(), roundi(prop.charm() * 100.0)], 22, UiKit.GOLD)
		_line("Fell trees for logs. The carrier also brings timber: order it in the ledger in your shop.")
		_line("A pretty place brings more people from the road.", 19, UiKit.DIM)


# ---------------------------------------------------------------- placing

func choose(k: String) -> void:
	_drop_ghost()
	selected = null
	if Property.catalogue()[k].has("shop") or Property.catalogue()[k].has("room"):
		if prop.place(k, Vector2.ZERO, 0.0):
			selected = prop.all[-1]
			game.world.hud.toast("It is marked out at your shop. You can go on selling until it is finished.")
		refresh()
		return
	kind = k
	_make_ghost()
	_show_info()


func _start_move(s: Structure) -> void:
	_drop_ghost()
	moving = s
	selected = null
	kind = s.kind
	yaw = s.rotation.y
	s.visible = false
	s._body.visible = false
	_make_ghost()
	_show_info()


func _make_ghost() -> void:
	var d: Dictionary = Property.catalogue()[kind]
	_ghost = Node3D.new()
	game.add_child(_ghost)
	var parts := []
	if d.model != "":
		parts.append([d.model, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * float(d.get("scale", 1.0))), Vector3.ZERO)])
	if d.has("works"):
		for b: Array in WorksData.works()[d.works].get("beds", []):
			parts.append(["bed_soil", Transform3D(Basis(Vector3.UP, b[3]), Vector3(b[0], b[1], b[2]))])
	for q: Array in parts:
		var n: Node3D = (load(Structure.path_of(q[0])) as PackedScene).instantiate()
		n.transform = q[1]
		_ghost.add_child(n)
	for mi: MeshInstance3D in _ghost.find_children("*", "MeshInstance3D", true, false):
		mi.material_override = _ghost_mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var r := Structure.outline(kind)
	var pm := PlaneMesh.new()
	pm.size = r.size
	pm.center_offset = Vector3(r.get_center().x, 0, r.get_center().y)
	_pad.mesh = pm
	_pad.visible = true


func _drop_ghost() -> void:
	if _ghost:
		_ghost.queue_free()
		_ghost = null
	if moving:
		moving.visible = true
		moving._body.visible = true
		moving = null
	kind = ""
	_pad.visible = false


func set_down() -> bool:
	if _why != "":
		game.world.hud.toast(_why)
		return false
	if moving:
		var s := moving
		s.visible = true
		prop.move(s, at, yaw)
		moving = null
		_drop_ghost()
		selected = s
		refresh()
		return true
	var s := prop.place(kind, at, yaw)
	if s == null:
		return false
	var again := kind
	if s.def.has("line"):   # The next piece of a fence continues this one.
		at += Vector2(float(s.def.line), 0).rotated(-yaw)
	if prop.problem(again) != "" or int(s.def.max) == 1:
		_drop_ghost()
		selected = s
	refresh()
	return true


func _ground_at(m: Vector2) -> Vector2:
	var from := _cam.project_ray_origin(m)
	var dir := _cam.project_ray_normal(m)
	var y := HomeGenerator.LEVEL
	var p := Vector3.ZERO
	for i in 5:
		p = from + dir * ((y - from.y) / minf(dir.y, -0.05))
		y = game.world.data.height_at(p.x, p.z)
	return Vector2(p.x, p.z)


func _pick(p: Vector2) -> Structure:
	for s in prop.all:
		if s.outline_here().grow(0.25).has_point((p - Vector2(s.position.x, s.position.z)).rotated(s.rotation.y)):
			return s
	return null


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed:
		match e.button_index:
			MOUSE_BUTTON_LEFT:
				if kind != "":
					set_down()
				else:
					selected = _pick(_ground_at(e.position))
					_show_info()
			MOUSE_BUTTON_RIGHT:
				_drop_ghost()
				selected = null
				_show_info()
			MOUSE_BUTTON_WHEEL_UP:
				_high = maxf(_high * 0.9, 9.0)
			MOUSE_BUTTON_WHEEL_DOWN:
				_high = minf(_high * 1.1, 80.0)


func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("interact_alt") and kind != "":
		yaw = wrapf(yaw + (-1.0 if Input.is_key_pressed(KEY_SHIFT) else 1.0) * PI / 12.0, -PI, PI)
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	var go := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	_look += go.rotated(-_turn) * delta * _high * 0.9
	_look = _look.limit_length(85.0)
	_turn += (float(Input.is_key_pressed(KEY_Q)) - float(Input.is_key_pressed(KEY_E))) * delta * 1.4
	var y := game.world.data.height_at(_look.x, _look.y)
	var aim := Vector3(_look.x, y, _look.y)
	var goal := Transform3D(Basis.IDENTITY, aim + Vector3(0, _high, _high * 0.72).rotated(Vector3.UP, _turn)).looking_at(aim, Vector3.UP)
	_cam.global_transform = _cam.global_transform.interpolate_with(goal, 1.0 - exp(-delta * 9.0))
	if kind == "":
		_state.text = ""
		return
	if DisplayServer.get_name() != "headless" and not game.has_meta("fixed_ghost"):
		at = _ground_at(get_viewport().get_mouse_position())
	_update_ghost()


func _update_ghost() -> void:
	var here := Vector3(at.x, game.world.data.height_at(at.x, at.y), at.y)
	_ghost.transform = Transform3D(Basis(Vector3.UP, yaw), here)
	_pad.transform = Transform3D(Basis(Vector3.UP, yaw), here + Vector3(0, 0.3, 0))
	_why = prop.blocked(kind, at, yaw, moving)
	_ghost_mat.albedo_color = GOOD if _why == "" else BAD
	(_pad.material_override as StandardMaterial3D).albedo_color = Color(_ghost_mat.albedo_color, 0.3)
	_state.text = _why if _why != "" else "Click to %s" % ("set it down here" if moving else "mark it out here")
	_state.add_theme_color_override("font_color", UiKit.MOSS if _why == "" else Color(0.95, 0.45, 0.3))
