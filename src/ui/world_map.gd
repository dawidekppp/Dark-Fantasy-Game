class_name WorldMap
extends CanvasLayer
## Parchment map. Only explored ground is drawn; known places get a drawing and a name, places heard of a pale one.
## Click a place to head for it, right click for an own mark.

signal closed

const CELLS := 128
const CELL_M := WorldData.SIZE / CELLS

var explored := PackedByteArray()
var _data: WorldData
var _canvas := MapCanvas.new()
var _mask_img: Image
var _mask: ImageTexture
var _dirty := false
var _info := UiKit.label("", 21, UiKit.BONE)
var _legend := MapLegend.new()
var _title := UiKit.label("The known land", 28, UiKit.GOLD, true)
var _home_button: Button
var _reach := WorldData.HALF        ## Part of the sheet that counts as the land, from its middle.


func _init() -> void:
	layer = 8
	visible = false
	explored.resize(CELLS * CELLS)


func setup(data: WorldData, image: Image, chart: Chart, poi: PoiStreamer) -> void:
	_data = data
	var root := Control.new()
	root.theme = UiKit.theme()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(root)
	var bg := ColorRect.new()
	bg.color = Color(0.025, 0.022, 0.02, 0.93)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(bg)
	_mask_img = Image.create_from_data(CELLS, CELLS, false, Image.FORMAT_L8, explored)
	_mask = ImageTexture.create_from_image(_mask_img)
	_canvas.map_tex = ImageTexture.create_from_image(image)
	_canvas.poi = poi
	_canvas.chart = chart
	_canvas.data = data
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/map.gdshader")
	mat.set_shader_parameter("mask", _mask)
	mat.set_shader_parameter("noise_tex", load("res://assets/textures/noise_rgb.png"))
	_canvas.sheet_material = mat
	_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(_canvas)
	_canvas.build()
	_canvas.pointed.connect(func(text: String) -> void: _info.text = text)
	var top := PanelContainer.new()
	top.add_theme_stylebox_override("panel", UiKit.box(UiKit.PANEL, Color(0.42, 0.35, 0.22, 0.65), 1, 14.0))
	top.position = Vector2(28, 24)
	root.add_child(top)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	top.add_child(v)
	v.add_child(_title)
	_info.custom_minimum_size = Vector2(330, 128)
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_info)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	v.add_child(row)
	row.add_child(GamePanel.small_button("To me", _canvas.center_on_player))
	_home_button = GamePanel.small_button("Home", func() -> void: _canvas.center_on(Vector2(data.settlement.x, data.settlement.z)))
	row.add_child(_home_button)
	row.add_child(GamePanel.small_button("Legend", func() -> void: _legend.visible = not _legend.visible))
	row.add_child(GamePanel.small_button("Close  M", func() -> void: closed.emit()))
	_legend.visible = false
	v.add_child(_legend)
	var hint := UiKit.label("Drag to move, scroll to zoom. Click a place to head for it, right click to set or remove your own mark.", 18, UiKit.DIM)
	hint.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 18)
	hint.grow_horizontal = Control.GROW_DIRECTION_BOTH
	hint.grow_vertical = Control.GROW_DIRECTION_BEGIN
	UiKit.shadowed(hint)
	root.add_child(hint)


## An expedition uses only the middle of the sheet: open closer, and count only that part as the land.
func show_region(reach: float, title: String) -> void:
	_reach = reach
	_title.text = title
	_home_button.text = "Camp"
	_canvas._zoom = clampf(WorldData.HALF / reach * 0.95, 1.0, 6.0)


## Marks ground around the player as seen; high ground reveals more.
func reveal(p: Vector3) -> void:
	_lift(Vector2(p.x, p.z), 3.6 + clampf((p.y - 60.0) / 70.0, 0.0, 6.0))


## A look from high up.
func reveal_around(p: Vector2, metres: float) -> void:
	_lift(p, metres / CELL_M)


func _lift(p: Vector2, r: float) -> void:
	var cx := (p.x + WorldData.HALF) / CELL_M
	var cz := (p.y + WorldData.HALF) / CELL_M
	for z in range(maxi(int(cz - r), 0), mini(int(cz + r) + 1, CELLS)):
		for x in range(maxi(int(cx - r), 0), mini(int(cx + r) + 1, CELLS)):
			var d := Vector2(x + 0.5 - cx, z + 0.5 - cz).length()
			var v := int(clampf((r - d) / 1.4, 0.0, 1.0) * 255.0)
			if v > explored[z * CELLS + x]:
				explored[z * CELLS + x] = v
				_dirty = true


func explored_fraction() -> float:
	var n := 0
	for b in explored:
		n += 1 if b > 100 else 0
	return minf(float(n) / (explored.size() * pow(_reach / WorldData.HALF, 2.0)), 1.0)


func open(player: Vector3, yaw: float) -> void:
	if _dirty:
		_mask_img.set_data(CELLS, CELLS, false, Image.FORMAT_L8, explored)
		_mask.update(_mask_img)
		_dirty = false
	_canvas.player = Vector2(player.x, player.z)
	_canvas.player_yaw = yaw
	if _reach < WorldData.HALF:   # The whole land of an expedition fits on the screen.
		_canvas.center_on(Vector2.ZERO)
	else:
		_canvas.center_on_player()
	_info.text = "%.1f%% of the land explored, %d places visited." % [explored_fraction() * 100.0, _canvas.poi.found.size()]
	visible = true


class MapLegend extends GridContainer:
	func _init() -> void:
		columns = 2
		add_theme_constant_override("h_separation", 14)
		var seen := {}
		for t: String in PlaceInfo.KINDS:
			var k: Array = PlaceInfo.KINDS[t]
			if seen.has(k[1]):
				continue
			seen[k[1]] = true
			var h := HBoxContainer.new()
			h.add_child(BoardPanel.MarkIcon.new(30.0))
			h.get_child(0).set("what", k[1])
			h.add_child(UiKit.label({house = "Farm, hut, hamlet", tent = "Camp", tower = "Tower", ruin = "Ruin", cave = "Cave", swords = "Battlefield"}.get(k[1], k[0]), 18, UiKit.DIM))
			add_child(h)


class MapCanvas extends Control:
	signal pointed(text: String)

	const INK := Color(0.13, 0.10, 0.07)
	const HOME := Color(0.45, 0.10, 0.07)
	const GOAL := Color(0.72, 0.16, 0.08)
	var map_tex: Texture2D
	var sheet_material: Material
	var poi: PoiStreamer
	var chart: Chart
	var data: WorldData
	var player := Vector2.ZERO
	var player_yaw := 0.0
	var _zoom := 1.6
	var _center := Vector2.ZERO
	var _sheet := TextureRect.new()
	var _marks := Control.new()
	var _font := UiKit.body_font()
	var _over := ""
	var _press := Vector2.ZERO

	func build() -> void:
		clip_contents = true
		_sheet.texture = map_tex
		_sheet.material = sheet_material
		_sheet.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_sheet.mouse_filter = MOUSE_FILTER_IGNORE
		add_child(_sheet)
		_marks.set_anchors_preset(PRESET_FULL_RECT)
		_marks.mouse_filter = MOUSE_FILTER_IGNORE
		_marks.draw.connect(_draw_marks)
		add_child(_marks)

	func center_on_player() -> void:
		center_on(player)

	func center_on(p: Vector2) -> void:
		_center = p
		_layout()

	func _side() -> float:
		return minf(size.x, size.y) * 0.94 * _zoom

	func _to_screen(p: Vector2) -> Vector2:
		return size * 0.5 + (p - _center) / WorldData.SIZE * _side()

	func _to_land(s: Vector2) -> Vector2:
		return (s - size * 0.5) / _side() * WorldData.SIZE + _center

	func _layout() -> void:
		var half := WorldData.HALF * maxf(1.0 - 0.8 / _zoom, 0.0)
		_center = _center.clamp(Vector2(-half, -half), Vector2(half, half))
		_sheet.position = _to_screen(Vector2(-WorldData.HALF, -WorldData.HALF))
		_sheet.size = Vector2.ONE * _side()
		_marks.queue_redraw()

	## Known place under the pointer, or an empty dictionary.
	func _place_at(s: Vector2) -> Dictionary:
		var best := {}
		var gap := 20.0
		for p in data.pois:
			if chart.knows(p.id):
				var d := _to_screen(Vector2(p.x, p.z)).distance_to(s)
				if d < gap:
					gap = d
					best = p
		return best

	func _pin_at(s: Vector2) -> int:
		for i in chart.pins.size():
			if _to_screen(Vector2(chart.pins[i].x, chart.pins[i].z)).distance_to(s) < 18.0:
				return i
		return -1

	func _gui_input(e: InputEvent) -> void:
		if e is InputEventMouseMotion:
			if e.button_mask & MOUSE_BUTTON_MASK_LEFT:
				_center -= e.relative / _side() * WorldData.SIZE
				_layout()
			else:
				_point(e.position)
		elif e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
			if e.pressed:
				_press = e.position
			elif e.position.distance_to(_press) < 5.0:
				_choose(e.position)
		elif e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_RIGHT:
			var i := _pin_at(e.position)
			if i >= 0:
				chart.remove_pin(i)
			else:
				var at := _to_land(e.position)
				if absf(at.x) < WorldData.HALF and absf(at.y) < WorldData.HALF:
					chart.add_pin(at.x, at.y)
			_marks.queue_redraw()
		elif e is InputEventMouseButton and e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			var before := _to_land(e.position)
			_zoom = clampf(_zoom * (1.18 if e.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.18), 1.0, 8.0)
			_center = before - (e.position - size * 0.5) / _side() * WorldData.SIZE
			_layout()

	func _choose(s: Vector2) -> void:
		var p := _place_at(s)
		var i := _pin_at(s)
		if not p.is_empty():
			chart.track_place(p.id)
		elif i >= 0:
			chart.track_point(chart.pins[i].x, chart.pins[i].z)
		_marks.queue_redraw()

	func _point(s: Vector2) -> void:
		var p := _place_at(s)
		var id: String = p.get("id", "")
		if id == _over:
			return
		_over = id
		_marks.queue_redraw()
		if p.is_empty():
			return
		var at := Vector2(p.x, p.z)
		var been := chart.is_found(id)
		pointed.emit("%s\n%s, %s to the %s\n%s" % [p.name, PlaceInfo.title(p.type), PlaceInfo.distance_text(player.distance_to(at)), PlaceInfo.bearing(player, at), PlaceInfo.text(p.type) if been else "Not visited yet. %s." % PlaceInfo.DANGER[PlaceInfo.danger(p.type)]])

	func _write(s: Vector2, text: String, ink: Color, px := 20) -> void:
		_marks.draw_string_outline(_font, s, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 5, Color(0.86, 0.80, 0.66, 0.8))
		_marks.draw_string(_font, s, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, ink)

	func _draw_marks() -> void:
		var names: Array[Array] = []
		var goal := chart.goal()
		if goal != Vector2.INF:
			_marks.draw_dashed_line(_to_screen(player), _to_screen(goal), Color(GOAL, 0.75), 2.5, 9.0)
		for p in data.pois:
			if not chart.knows(p.id):
				continue
			var s := _to_screen(Vector2(p.x, p.z))
			var home: bool = p.type in ["settlement", "arrival"]
			var been := chart.is_found(p.id)
			var ink := HOME if home else (INK if been else Color(0.30, 0.24, 0.17, 0.85))
			var r := (13.0 if home else 10.0) * (1.25 if _over == p.id else 1.0)
			_marks.draw_circle(s, r * 1.5, Color(0.86, 0.80, 0.66, 0.75 if been else 0.5))
			if not been:
				_marks.draw_arc(s, r * 1.5, 0, TAU, 24, Color(ink, 0.6), 1.2, true)
			PlaceInfo.draw(_marks, PlaceInfo.icon(p.type), s, r, ink)
			if home or been or _zoom > 2.2 or _over == p.id:
				names.append([home or _over == p.id, s + Vector2(r * 1.5 + 4, 6), p.name, ink, 20 if been else 18])
		names.sort_custom(func(a: Array, b: Array) -> bool: return a[0] and not b[0])
		var used: Array[Rect2] = []   # Names that would run into each other wait until the player zooms in.
		for n in names:
			var box := Rect2(n[1] - Vector2(0, 16), _font.get_string_size(n[2], HORIZONTAL_ALIGNMENT_LEFT, -1, n[4]))
			if n[0] or not used.any(func(u: Rect2) -> bool: return u.intersects(box)):
				used.append(box)
				_write(n[1], n[2], n[3], n[4])
		for q in chart.pins:
			var s := _to_screen(Vector2(q.x, q.z))
			_marks.draw_line(s, s - Vector2(0, 20), INK, 2.5, true)
			_marks.draw_colored_polygon(PackedVector2Array([s - Vector2(0, 22), s - Vector2(-14, 17), s - Vector2(0, 11)]), GOAL)
		if goal != Vector2.INF:
			_marks.draw_arc(_to_screen(goal), 20.0, 0, TAU, 28, GOAL, 2.5, true)
		var c := _to_screen(player)
		var d := Vector2(sin(player_yaw), cos(player_yaw))
		var q := d.orthogonal()
		_marks.draw_colored_polygon(PackedVector2Array([c + d * 18, c - d * 10 + q * 11, c - d * 4, c - d * 10 - q * 11]), Color(0.05, 0.03, 0.02))
		_marks.draw_colored_polygon(PackedVector2Array([c + d * 14, c - d * 7 + q * 7.5, c - d * 3, c - d * 7 - q * 7.5]), Color(0.80, 0.22, 0.14))
