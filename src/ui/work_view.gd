class_name WorkView
extends Control
## Base of the hands-on views outside the kitchen: camera at the bench, help on top, facts on the right,
## buttons and goods at the bottom, and the result of the work.

var ui: GameUi
var game: Gameplay
var side := VBoxContainer.new()
var buttons := HBoxContainer.new()
var strip := HBoxContainer.new()
var cam := Camera3D.new()
var _help := UiKit.shadowed(UiKit.label("", 21, UiKit.BONE))
var _result: Control
var _aside: Array[Villager] = []      ## People who would stand in the picture.


func frame(u: GameUi, title: String, help: String, eye: Vector3, target: Vector3) -> void:
	ui = u
	game = u.game
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	cam.fov = 52.0
	cam.near = 0.05
	cam.far = 9000.0
	game.add_child(cam)
	cam.global_transform = game.world.rig.camera.global_transform
	cam.make_current()
	game.world.player.visible = false
	game.world.hud.visible = false
	create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT).tween_property(cam, "global_transform", Transform3D(Basis.IDENTITY, eye).looking_at(target, Vector3.UP), 0.55)
	var watch := Timer.new()
	watch.wait_time = 0.15
	watch.timeout.connect(_clear_view.bind((eye + target) * 0.5 - Vector3(0, 1.4, 0)))
	add_child(watch)
	watch.start()
	var top := VBoxContainer.new()
	top.set_anchors_and_offsets_preset(PRESET_TOP_LEFT, PRESET_MODE_MINSIZE, 34)
	top.add_child(UiKit.shadowed(UiKit.label(title, 36, UiKit.GOLD, true)))
	_help.text = help
	top.add_child(_help)
	add_child(top)
	var bottom := PanelContainer.new()
	bottom.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE, PRESET_MODE_MINSIZE, 24)
	bottom.grow_vertical = GROW_DIRECTION_BEGIN
	add_child(bottom)
	var bv := VBoxContainer.new()
	bv.add_theme_constant_override("separation", 10)
	bottom.add_child(bv)
	buttons.add_theme_constant_override("separation", 8)
	bv.add_child(buttons)
	var sc := ScrollContainer.new()
	sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.custom_minimum_size.y = 100
	strip.add_theme_constant_override("separation", 6)
	sc.add_child(strip)
	bv.add_child(sc)
	var right := PanelContainer.new()
	right.set_anchors_and_offsets_preset(PRESET_TOP_RIGHT, PRESET_MODE_MINSIZE, 28)
	right.grow_horizontal = GROW_DIRECTION_BEGIN
	add_child(right)
	side.custom_minimum_size.x = 400
	side.add_theme_constant_override("separation", 8)
	right.add_child(side)


## Hired hands go on working, but do not stand in front of the camera.
func _clear_view(middle: Vector3) -> void:
	for n in get_tree().get_nodes_in_group("interactable"):
		if n is Villager and n.visible and n.global_position.distance_to(middle) < 2.4:
			n.visible = false
			_aside.append(n)


func leave() -> void:
	game.world.player.visible = true
	game.world.hud.visible = true
	game.world.rig.camera.make_current()
	for v in _aside:
		if is_instance_valid(v):
			v.visible = true
	cam.queue_free()
	queue_free()


func keeps_key(_e: InputEvent) -> bool:
	return false


func refresh() -> void:
	pass


func line(parent: Control, t: String, c := UiKit.BONE, px := 20) -> Label:
	var l := UiKit.label(t, px, c)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 390
	parent.add_child(l)
	return l


## Screen position of a point in the world.
func on_screen(p: Vector3) -> Vector2:
	return cam.unproject_position(p)


## Finished goods: first into `to`, then the pack, then on the floor.
func hand_over(s: ItemStack, to: Inventory) -> void:
	for inv: Inventory in [to, game.pack]:
		if s.count > 0:
			inv.add(s)
	if s.count > 0:
		game.drop_stack(s, game.world.player.global_position)


func show_result(s: ItemStack, notes: PackedStringArray) -> void:
	if is_instance_valid(_result):
		_result.queue_free()
	var p := PanelContainer.new()
	p.set_anchors_and_offsets_preset(PRESET_CENTER)
	p.grow_horizontal = GROW_DIRECTION_BOTH
	p.grow_vertical = GROW_DIRECTION_BOTH
	p.mouse_filter = MOUSE_FILTER_IGNORE
	var v := VBoxContainer.new()
	p.add_child(v)
	if s:
		var t := TextureRect.new()
		t.texture = Items.icon(s.id)
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		t.custom_minimum_size = Vector2(380, 170)
		v.add_child(t)
		v.add_child(UiKit.label("%s x%d" % [s.title(), s.count], 30, UiKit.GOLD, true))
		v.add_child(UiKit.label("%s quality, worth %d each" % [ItemStack.TIERS[s.tier()], roundi(s.unit_value())], 23, ItemStack.TIER_COLORS[s.tier()]))
	for n in notes:
		v.add_child(UiKit.label(n, 20, UiKit.DIM))
	for l in v.get_children():
		if l is Label:
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(p)
	_result = p
	var tw := p.create_tween()
	tw.tween_interval(3.6)
	tw.tween_property(p, "modulate:a", 0.0, 0.7)
	tw.tween_callback(p.queue_free)
