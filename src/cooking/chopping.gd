class_name Chopping
extends Node3D
## Food on the cutting board. Up to four pieces of one kind, cut along marks with the cleaver.

signal finished(s: ItemStack)

const WIDTH := 0.34

var kitchen: Kitchen
var stack: ItemStack
var from: Inventory
var marks: Array[float] = []       ## Positions along x, relative to the board.
var done: Array[bool] = []
var score := 0.0
var blade_x := 0.0
var _items := Node3D.new()
var _lines: Array[MeshInstance3D] = []
var _drop := 0.0
var _end := -1.0


func setup(k: Kitchen) -> void:
	kitchen = k
	position = (k.stations.board as Node3D).position + Vector3(0, 0.036, 0)
	add_child(_items)


func accepts(s: ItemStack) -> bool:
	return _end < 0.0 and (stack == null or (stack.id == s.id and stack.count < 4 and not done.has(true)))


func add(s: ItemStack, source: Inventory) -> void:
	from = source
	if stack == null:
		stack = s
	else:
		var c := stack.count + s.count
		stack.quality = lerpf(stack.quality, s.quality, 1.0 / c)
		stack.fresh = lerpf(stack.fresh, s.fresh, 1.0 / c)
		stack.count = c
	_lay()


func _lay() -> void:
	GamePanel.clear(_items)
	_lines.clear()
	marks.clear()
	done.clear()
	score = 0.0
	var size := ShelfFixture.size_of(stack.id)
	var cell := WIDTH / stack.count
	var fit := minf(1.1, minf(cell * 0.95 / maxf(size.x, 0.02), 0.24 / maxf(size.z, 0.02)))
	for i in stack.count:
		var m := Items.model(stack.id)
		m.scale = Vector3.ONE * fit
		m.position.x = -WIDTH * 0.5 + cell * (i + 0.5)
		_items.add_child(m)
	var n := 3 + stack.count
	for i in n:
		marks.append(-WIDTH * 0.5 + WIDTH * (i + 0.5) / n)
		done.append(false)
		var line := MeshInstance3D.new()
		var b := BoxMesh.new()
		b.size = Vector3(0.003, 0.002, 0.27)
		line.mesh = b
		line.position = Vector3(marks[i], 0.001, 0.0)
		line.material_override = MaterialLibrary.get_material("glow_flame")
		_items.add_child(line)
		_lines.append(line)


func aim(x: float, delta: float) -> void:
	blade_x = clampf(x - position.x, -0.24, 0.24)
	_drop = maxf(_drop - delta * 6.0, 0.0)
	var c := kitchen.cleaver
	if stack:
		var lift := 0.0 if _drop > 0.6 else lerpf(0.13, 0.0, _drop / 0.6)
		c.position = position + Vector3(blade_x, 0.004 + lift, 0.0)
		c.rotation = Vector3(0, -PI / 2, 0)
	else:
		c.position = Kitchen.TABLE + Vector3(-0.2, 0.012, 0.16)
		c.rotation = Vector3(PI / 2, 0.4, 0)
	if _end >= 0.0:
		_end -= delta
		if _end < 0.0:
			_finish()


## Brings the blade down. Close to a mark counts, the closer the better.
func cut() -> void:
	if stack == null or _end >= 0.0:
		return
	_drop = 1.0
	kitchen.game.sound(&"chop")
	var best := -1
	for i in marks.size():
		if not done[i] and (best < 0 or absf(marks[i] - blade_x) < absf(marks[best] - blade_x)):
			best = i
	var easy := 1.5 if kitchen.game.book.has(&"knives") else 1.0
	var off := absf(marks[best] - blade_x)
	if off > 0.045 * easy:
		return
	done[best] = true
	score += 1.0 - clampf((off - 0.004) / (0.032 * easy), 0.0, 1.0)
	_lines[best].visible = false
	# The gap the blade leaves, and a few crumbs.
	var gap := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = Vector3(0.006, 0.003, 0.25)
	gap.mesh = b
	gap.position = Vector3(blade_x, 0.0015, 0)
	gap.material_override = MaterialLibrary.get_material("c_b48a58_85")
	_items.add_child(gap)
	var crumbs := FoodLook.pieces(FoodLook.color(stack.id), 5, Vector3(0.03, 0.01, 0.13), best * 7 + 1, 0.6)
	crumbs.position.x = blade_x
	_items.add_child(crumbs)
	if not done.has(false):
		_end = 0.55
		GamePanel.clear(_items)
		_items.add_child(FoodLook.pieces(FoodLook.color(stack.id), mini(stack.count * 16, 60), Vector3(0.15, 0.03, 0.10), 5, 1.2))


func _finish() -> void:
	var s := stack
	s.prep = &"chop"
	s.prep_quality = clampf(score / marks.size(), 0.05, 1.0)
	stack = null
	GamePanel.clear(_items)
	finished.emit(s)


func give_back() -> void:
	if stack:
		if _end >= 0.0:
			stack.prep = &"chop"
			stack.prep_quality = clampf(score / marks.size(), 0.05, 1.0)
		if from.add(stack) == 0:
			kitchen.game.pack.add(stack)
		stack = null
		_end = -1.0
		GamePanel.clear(_items)
	aim(0.0, 1.0)


func status() -> String:
	if stack == null:
		return "Board is empty"
	return "%s x%d   %d cuts left" % [stack.def().title, stack.count, done.count(false)]
