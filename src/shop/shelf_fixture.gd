class_name ShelfFixture
extends Node3D
## A shelf or table with places for goods. Shows what is on it, piece by piece.

signal changed

const SLOT_LITRES := 26.0

var id := ""
var title := ""
var slots: Array[ItemStack] = []
var focus := 0                    ## Place the player looks at.
var enabled := true
var stand := Vector3.ZERO         ## Where a customer stands to look at it, in shop coordinates.
var kind := "shelf"               ## shelf, table or showcase: the furniture it is.
var wish: Array[StringName] = []  ## What the player last sold from each place, for filling up again.
var _game: Gameplay
var _spots: Array[Vector3] = []
var _space := Vector3(0.58, 0.42, 0.38)
var _shown: Array[Node3D] = []
var _tags: Array[Label3D] = []


static func create(game: Gameplay, name_id: String, label: String, piece: String) -> ShelfFixture:
	var s := ShelfFixture.new()
	s._game = game
	s.id = name_id
	s.title = label
	s.kind = piece
	var table := piece == "table"
	var glass := piece == "showcase"
	var m: Node3D = (load("res://assets/models/shop/%s.glb" % ("table_display" if table else ("showcase" if glass else "shelf"))) as PackedScene).instantiate()
	MaterialLibrary.apply(m)
	s.add_child(m)
	if table:
		s._space = Vector3(0.5, 0.6, 0.4)
		for z: float in [-0.24, 0.24]:
			for x: float in [-0.55, 0.0, 0.55]:
				s._spots.append(Vector3(x, 0.789, z))
	elif glass:
		s._space = Vector3(0.5, 0.34, 0.36)
		for y: float in [0.96, 0.60]:
			for x: float in [-0.31, 0.31]:
				s._spots.append(Vector3(x, y, 0.0))
	else:
		for y: float in [1.568, 1.068, 0.568]:
			for x: float in [-0.65, 0.0, 0.65]:
				s._spots.append(Vector3(x, y, 0.02))
	s.slots.resize(s._spots.size())
	s._shown.resize(s._spots.size())
	s.wish.resize(s._spots.size())
	for i in s._spots.size():
		var t := Label3D.new()
		t.font = UiKit.body_font()
		t.font_size = 40
		t.pixel_size = 0.0011
		t.outline_size = 0
		t.modulate = Color(0.16, 0.10, 0.06)
		t.shaded = true
		t.visibility_range_end = 7.0
		if table:
			t.position = s._spots[i] + Vector3(0, 0.004, 0.2)
			t.rotation.x = -PI / 2
			t.modulate = Color(0.85, 0.75, 0.52)
		elif glass:
			t.position = Vector3(s._spots[i].x, s._spots[i].y - 0.035, 0.318)
			t.modulate = Color(0.92, 0.82, 0.58)
		else:
			t.position = Vector3(s._spots[i].x, s._spots[i].y + 0.012, 0.242)
		s.add_child(t)
		s._tags.append(t)
	var h := Hotspot.new({shelf = Vector3(2.0, 1.7, 0.6), table = Vector3(1.75, 0.9, 1.05), showcase = Vector3(1.35, 1.0, 0.7)}[piece], {shelf = Vector3(0, 1.1, 0.05), table = Vector3(0, 0.75, 0), showcase = Vector3(0, 0.85, 0)}[piece])
	h.visual = null
	h.aim = s._aim
	h.prompt = s._prompt
	h.action = func() -> void: game.ui.open_shelf(s)
	h.alt_prompt = func() -> String: return "Fill up from the stores" if s.refill(true) > 0 else ""
	h.alt_action = func() -> void:
		var n := s.refill()
		game.sound(&"place", s.global_position)
		game.ui.notice("%d pieces put out on the %s" % [n, s.title.to_lower()])
	s.add_child(h)
	return s


func set_enabled(on: bool) -> void:
	enabled = on
	visible = on
	process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED


func _aim(p: Vector3) -> void:
	var l := to_local(p)
	var best := INF
	for i in _spots.size():
		var d := (_spots[i] + Vector3(0, 0.15, 0) - l) * Vector3(1, 1, 0.3 if _spots.size() == 9 else 1.0)
		if d.length() < best:
			best = d.length()
			focus = i


func _prompt() -> String:
	var s := slots[focus]
	if s == null:
		return "Stock %s   empty place" % title.to_lower()
	return "%s x%d   %d coins each" % [s.title(), s.count, _game.book.asking(s)]


static func capacity(id_: StringName) -> int:
	return clampi(int(SLOT_LITRES / Items.of(id_).bulk), 1, Items.of(id_).stack)


## Puts out more of what each place had before, from the stores of the shop and the pack. Returns the pieces moved.
func refill(only_look := false) -> int:
	var moved := 0
	for i in slots.size():
		var id := slots[i].id if slots[i] else wish[i]
		if id == &"" or (slots[i] and slots[i].count >= capacity(id)):
			continue
		for inv: Inventory in _game.shop.all_stores() + ([_game.pack] as Array[Inventory]):
			for s: ItemStack in inv.stacks.duplicate():
				if s.id != id or s.fresh <= 0.3 or s.prep != &"" or (slots[i] and not slots[i].can_merge(s)):
					continue
				if only_look:
					return 1
				var part := s.copy()
				var n := put(i, part)
				if n > 0:
					inv.take(s, n)
					moved += n
	return moved


## Behind glass, and with a lock on it, a dear thing looks worth its price.
func allure(s: ItemStack) -> float:
	return 1.0 + 0.12 * s.def().rarity if kind == "showcase" else 1.0


## Adds goods to a place. Returns how many went in.
func put(i: int, src: ItemStack, n := 9999) -> int:
	if not src.def().sellable or src.prep != &"":
		return 0
	var cap := capacity(src.id)
	var moved := 0
	if slots[i] == null:
		var part := src.copy(mini(mini(src.count, n), cap))
		src.count -= part.count
		slots[i] = part
		moved = part.count
	elif slots[i].id == src.id:
		var room := cap - slots[i].count
		if slots[i].can_merge(src):
			moved = slots[i].absorb(src, mini(n, room))
	if moved > 0:
		wish[i] = slots[i].id
		_show(i)
		changed.emit()
	return moved


func take(i: int, n: int) -> ItemStack:
	var s := slots[i]
	if s == null:
		return null
	var out := s.copy(mini(n, s.count))
	s.count -= out.count
	if s.count <= 0:
		slots[i] = null
	_show(i)
	changed.emit()
	return out


func take_back(i: int) -> void:
	var s := slots[i]
	if s == null:
		return
	wish[i] = &""   # Taken off by hand: this place is free for something else.
	if s.def().two_handed:
		if _game.lift(s) and s.count <= 0:
			slots[i] = null
	else:
		_game.pack.add(s)
		if s.count <= 0:
			slots[i] = null
		else:
			_game.world.hud.toast("Your pack is full.")
	_game.sound(&"pickup")
	_show(i)
	changed.emit()


func spot(i: int) -> Vector3:
	return to_global(_spots[i])


func refresh() -> void:
	for i in slots.size():
		_show(i)


func update_tags() -> void:
	for i in slots.size():
		_tags[i].text = "" if slots[i] == null else str(_game.book.asking(slots[i]))


func _show(i: int) -> void:
	if _shown[i]:
		_shown[i].queue_free()
		_shown[i] = null
	update_tags()
	var s := slots[i]
	if s == null:
		return
	var root := Node3D.new()
	root.position = _spots[i]
	add_child(root)
	_shown[i] = root
	var box := size_of(s.id)
	var fit := minf(1.0, minf(_space.x / maxf(minf(box.x, box.z * 2.0), 0.01), minf(_space.y / maxf(box.y, 0.01), _space.z / maxf(minf(box.z, box.x), 0.01))))
	var turned := box.z > box.x * 1.2
	var w := (box.z if turned else box.x) * fit + 0.02
	var d := (box.x if turned else box.z) * fit + 0.02
	var nx := clampi(int(_space.x / w), 1, 5)
	var nz := clampi(int(_space.z / d), 1, 3)
	var layers := clampi(int(_space.y / (box.y * fit + 0.01)), 1, 2) if s.def().food not in [&"dish", &"drink", &"herb", &"mushroom"] else 1
	var rng := RandomNumberGenerator.new()
	rng.seed = i * 77 + 5
	for k in mini(s.count, mini(nx * nz * layers, 14)):
		var m := Items.model(s.id)
		m.scale = Vector3.ONE * fit
		var row := (k / nx) % nz
		m.position = Vector3((k % nx - (nx - 1) * 0.5) * w, (k / (nx * nz)) * box.y * fit, ((nz - 1) * 0.5 - row) * d)
		m.rotation.y = (PI / 2 if turned else 0.0) + rng.randf_range(-0.12, 0.12)
		root.add_child(m)
		for mi: MeshInstance3D in m.find_children("*", "MeshInstance3D", true, false):
			mi.visibility_range_end = 26.0
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


static var _sizes: Dictionary[StringName, Vector3] = {}

static func size_of(item: StringName) -> Vector3:
	if not _sizes.has(item):
		var n := Items.model(item)
		var mi: MeshInstance3D = n.find_children("*", "MeshInstance3D", true, false)[0]
		var b := mi.mesh.get_aabb()
		_sizes[item] = b.size
		n.free()
	return _sizes[item]


func to_dict() -> Dictionary:
	var d := {}
	for i in slots.size():
		if slots[i]:
			d[str(i)] = slots[i].to_dict()
		elif wish[i] != &"":
			d[str(i)] = {wish = String(wish[i])}
	return d


func from_dict(d: Dictionary) -> void:
	for k: String in d:
		if int(k) < slots.size():
			if d[k].has("wish"):
				wish[int(k)] = StringName(d[k].wish) if Items.has(StringName(d[k].wish)) else &""
				continue
			slots[int(k)] = ItemStack.from_dict(d[k])
			wish[int(k)] = slots[int(k)].id if slots[int(k)] else &""
	refresh()
