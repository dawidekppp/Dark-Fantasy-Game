class_name Inventory
extends RefCounted
## A place that holds item stacks: the pack, a chest, the pantry. Limited by bulk, and optionally by number of stacks.

signal changed

var title := ""
var max_bulk := 40.0
var max_stacks := 60
var spoil_rate := 1.0
var stacks: Array[ItemStack] = []


func _init(name := "", bulk := 40.0, rate := 1.0) -> void:
	title = name
	max_bulk = bulk
	spoil_rate = rate


func bulk() -> float:
	var b := 0.0
	for s in stacks:
		b += s.bulk()
	return b


func weight() -> float:
	var w := 0.0
	for s in stacks:
		w += s.weight()
	return w


func room_for(id: StringName) -> int:
	return maxi(int((max_bulk - bulk() + 0.0001) / maxf(Items.of(id).bulk, 0.001)), 0)


func count(id: StringName) -> int:
	var n := 0
	for s in stacks:
		if s.id == id:
			n += s.count
	return n


## Moves pieces out of `src` into this inventory. Returns how many fit; `src.count` is reduced by that.
func add(src: ItemStack, limit := 9999) -> int:
	var want := mini(mini(src.count, limit), room_for(src.id))
	var moved := 0
	for s in stacks:
		if moved < want and s.can_merge(src):
			moved += s.absorb(src, want - moved)
	while moved < want and stacks.size() < max_stacks:
		var part := src.copy(mini(want - moved, src.def().stack))
		stacks.append(part)
		src.count -= part.count
		moved += part.count
	if moved > 0:
		changed.emit()
	return moved


## Splits `n` pieces off a stack held here.
func take(s: ItemStack, n := 1) -> ItemStack:
	n = mini(n, s.count)
	var out := s.copy(n)
	s.count -= n
	if s.count <= 0:
		stacks.erase(s)
	changed.emit()
	return out


func move_to(other: Inventory, s: ItemStack, n: int) -> int:
	var part := s.copy(mini(n, s.count))
	var moved := other.add(part)
	if moved > 0:
		take(s, moved)
	return moved


func remove_id(id: StringName, n: int) -> bool:
	if count(id) < n:
		return false
	for s: ItemStack in stacks.duplicate():
		if s.id == id and n > 0:
			var k := mini(n, s.count)
			take(s, k)
			n -= k
	return true


func age(hours: float) -> void:
	for s in stacks:
		s.age(hours, spoil_rate)


func sort() -> void:
	stacks.sort_custom(func(a: ItemStack, b: ItemStack) -> bool:
		var x := a.def()
		var y := b.def()
		if x.category != y.category:
			return x.category < y.category
		return x.title < y.title if x.title != y.title else a.quality > b.quality)
	changed.emit()


func to_dict() -> Dictionary:
	return {bulk = max_bulk, stacks = stacks.map(func(s: ItemStack) -> Dictionary: return s.to_dict())}


func from_dict(d: Dictionary) -> void:
	max_bulk = d.get("bulk", max_bulk)
	stacks.clear()
	for e: Dictionary in d.get("stacks", []):
		var s := ItemStack.from_dict(e)
		if s:
			stacks.append(s)
	changed.emit()
