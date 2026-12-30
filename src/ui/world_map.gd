class_name WorldMap
extends CanvasLayer
## Parchment map. Only explored ground is drawn; discovered places get a marker and a name.

const CELLS := 128
const CELL_M := WorldData.SIZE / CELLS

var explored := PackedByteArray()
var _data: WorldData
var _canvas := MapCanvas.new()
var _mask_img: Image
var _mask: ImageTexture
var _dirty := false


func _init() -> void:
	layer = 8
	visible = false
	explored.resize(CELLS * CELLS)


func setup(data: WorldData, image: Image, poi: PoiStreamer) -> void:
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
	_canvas.data = data
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/map.gdshader")
	mat.set_shader_parameter("mask", _mask)
	mat.set_shader_parameter("noise_tex", load("res://assets/textures/noise_rgb.png"))
	_canvas.sheet_material = mat
	_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(_canvas)
	_canvas.build()
	var hint := UiKit.label("Drag to move, scroll to zoom, M to close", 18, UiKit.DIM)
	hint.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 18)
	hint.grow_horizontal = Control.GROW_DIRECTION_BOTH
	hint.grow_vertical = Control.GROW_DIRECTION_BEGIN
	root.add_child(hint)


## Marks ground around the player as seen; high ground reveals more.
func reveal(p: Vector3) -> void:
	var r := 3.6 + clampf((p.y - 60.0) / 70.0, 0.0, 6.0)
	var cx := (p.x + WorldData.HALF) / CELL_M
	var cz := (p.z + WorldData.HALF) / CELL_M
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
	return float(n) / explored.size()


func open(player: Vector3, yaw: float) -> void:
	if _dirty:
		_mask_img.set_data(CELLS, CELLS, false, Image.FORMAT_L8, explored)
		_mask.update(_mask_img)
		_dirty = false
	_canvas.player = Vector2(player.x, player.z)
	_canvas.player_yaw = yaw
	_canvas.center_on_player()
	visible = true


class MapCanvas extends Control:
	var map_tex: Texture2D
	var sheet_material: Material
	var poi: PoiStreamer
	var data: WorldData
	var player := Vector2.ZERO
	var player_yaw := 0.0
	var _zoom := 1.6
	var _center := Vector2.ZERO
	var _sheet := TextureRect.new()
	var _marks := Control.new()
	var _font := UiKit.body_font()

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
		_center = player
		_layout()

	func _side() -> float:
		return minf(size.x, size.y) * 0.94 * _zoom

	func _to_screen(p: Vector2) -> Vector2:
		return size * 0.5 + (p - _center) / WorldData.SIZE * _side()

	func _layout() -> void:
		var half := WorldData.HALF * maxf(1.0 - 0.8 / _zoom, 0.0)
		_center = _center.clamp(Vector2(-half, -half), Vector2(half, half))
		_sheet.position = _to_screen(Vector2(-WorldData.HALF, -WorldData.HALF))
		_sheet.size = Vector2.ONE * _side()
		_marks.queue_redraw()

	func _gui_input(e: InputEvent) -> void:
		if e is InputEventMouseMotion and e.button_mask & MOUSE_BUTTON_MASK_LEFT:
			_center -= e.relative / _side() * WorldData.SIZE
			_layout()
		elif e is InputEventMouseButton and e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			var before: Vector2 = (e.position - size * 0.5) / _side() * WorldData.SIZE + _center
			_zoom = clampf(_zoom * (1.18 if e.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.18), 1.0, 8.0)
			_center = before - (e.position - size * 0.5) / _side() * WorldData.SIZE
			_layout()

	func _draw_marks() -> void:
		for p in data.pois:
			if not poi.found.has(p.id):
				continue
			var s := _to_screen(Vector2(p.x, p.z))
			var home: bool = p.type == "settlement"
			var r := 8.0 if home else 5.5
			_marks.draw_colored_polygon(PackedVector2Array([s + Vector2(0, -r), s + Vector2(r, 0), s + Vector2(0, r), s + Vector2(-r, 0)]), Color(0.45, 0.10, 0.07) if home else Color(0.13, 0.10, 0.07))
			_marks.draw_string_outline(_font, s + Vector2(r + 5, 6), p.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, 5, Color(0.86, 0.80, 0.66, 0.75))
			_marks.draw_string(_font, s + Vector2(r + 5, 6), p.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(0.12, 0.09, 0.06))
		var c := _to_screen(player)
		var d := Vector2(sin(player_yaw), cos(player_yaw))
		var q := d.orthogonal()
		_marks.draw_colored_polygon(PackedVector2Array([c + d * 18, c - d * 10 + q * 11, c - d * 4, c - d * 10 - q * 11]), Color(0.05, 0.03, 0.02))
		_marks.draw_colored_polygon(PackedVector2Array([c + d * 14, c - d * 7 + q * 7.5, c - d * 3, c - d * 7 - q * 7.5]), Color(0.80, 0.22, 0.14))
