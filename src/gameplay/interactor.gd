class_name Interactor
extends Node
## Finds what the player can use, reports the prompt and runs the action. See Hotspot for the contract.

signal prompt_changed(main: String, alt: String)
signal hold_progress(f: float)

const REACH := 2.7
const MASK := 1 | Hotspot.LAYER

var enabled := true
var target: Node3D
var _player: Player
var _rig: CameraRig
var _glow := ShaderMaterial.new()
var _lit: Array[MeshInstance3D] = []
var _main := ""
var _alt := ""
var _held := 0.0
var _fallback := Callable()   ## Used when nothing is in reach, for fishing.


func setup(player: Player, rig: CameraRig, fallback: Callable) -> void:
	_player = player
	_rig = rig
	_fallback = fallback
	_glow.shader = load("res://shaders/focus.gdshader")


func _physics_process(delta: float) -> void:
	if _player == null:
		return
	var active := enabled and _player.controls_enabled and _player.health > 0.0
	_set_target(_find() if active else null)
	var main := ""
	var alt := ""
	if target:
		main = target.interact_prompt(_player)
		if target.has_method("interact_alt_prompt"):
			alt = target.interact_alt_prompt(_player)
	elif active and _fallback.is_valid():
		main = _fallback.call(false)
	if main != _main or alt != _alt:
		_main = main
		_alt = alt
		prompt_changed.emit(main, alt)
	if _held > 0.0:
		var need: float = target.interact_hold() if target and target.has_method("interact_hold") else 0.0
		if need <= 0.0 or not Input.is_action_pressed("interact"):
			_held = 0.0
			hold_progress.emit(0.0)
		else:
			_held += delta
			hold_progress.emit(minf(_held / need, 1.0))
			if _held >= need:
				_held = 0.0
				hold_progress.emit(0.0)
				var again := target as Hotspot
				if again and again.tool != "":
					again.interact(_player)
				else:
					_use()
				if again and again.repeat and is_instance_valid(again) and again == target and again.interact_prompt(_player) != "":
					_start_hold()


func _unhandled_input(event: InputEvent) -> void:
	if not enabled or _player == null or not _player.controls_enabled or event.is_echo():
		return
	if event.is_action_pressed("interact"):
		if target and _main != "":
			if target.has_method("interact_hold") and target.interact_hold() > 0.0:
				_start_hold()
			else:
				_use()
			get_viewport().set_input_as_handled()
		elif target == null and _fallback.is_valid() and _main != "":
			_fallback.call(true)
			get_viewport().set_input_as_handled()
	elif event.is_action_pressed("interact_alt") and target and _alt != "":
		target.interact_alt(_player)
		get_viewport().set_input_as_handled()


func _start_hold() -> void:
	_held = 0.001
	var spot := target as Hotspot
	if _player.seat == null and (target is Pickup or (spot and spot.tool != "")):   # Knocking ore loose, or work with a tool.
		_player.play_action("hammer" if target is Pickup else spot.tool, target.interact_hold())


## The hand moves with everything the player does.
func _use() -> void:
	var t := target
	if _player.seat == null and not _player.arms_full:
		_player.play_action("pickup" if t is Pickup and t.global_position.y < _player.global_position.y + 0.7 else ("talk" if t is Villager else "reach"), 1.2 if t is Villager else 0.0)
	t.interact(_player)


static func owner_of(n: Node) -> Node3D:
	while n and not n.is_in_group("interactable"):
		n = n.get_parent()
	return n as Node3D


func _find() -> Node3D:
	if _player.seat is Boat:
		for n: Node3D in get_tree().get_nodes_in_group("interactable"):   # What drifts beside the boat can be hauled in.
			if n is Pickup or n is SeaCreature:
				var at: Vector3 = n.nearest_point(_player.global_position) if n is SeaCreature else n.global_position
				if at.y > -1.5 and at.distance_to(_player.global_position) < 3.4 + (n.girth() if n is SeaCreature else 0.0) and n.interact_prompt(_player) != "":
					return n
		return (_player.seat as Boat).grip
	var space := _player.get_world_3d().direct_space_state
	var cam := _rig.camera
	var from := cam.global_position
	var dir := -cam.global_basis.z
	var chest := _player.global_position + Vector3(0, 1.1, 0)
	var q := PhysicsRayQueryParameters3D.create(from, from + dir * (_rig.distance + REACH + 1.0), MASK, [_player.get_rid()])
	var hit := space.intersect_ray(q)
	if hit:
		var o := owner_of(hit.collider)
		if o and _near(chest, hit.position) and o.interact_prompt(_player) != "":
			if o.has_method("interact_at"):
				o.interact_at(hit.position)
			return o
	# Nothing exactly under the cross: take the best thing close to the player and roughly ahead.
	var ball := SphereShape3D.new()
	ball.radius = 1.7
	var flat := Vector3(dir.x, 0, dir.z).normalized()
	var sq := PhysicsShapeQueryParameters3D.new()
	sq.shape = ball
	sq.transform.origin = chest + flat * 0.9 - Vector3(0, 0.3, 0)
	sq.collision_mask = Hotspot.LAYER   # Not layer 1: a wall alone can fill the whole result, one hit per triangle.
	sq.exclude = [_player.get_rid()]
	var best: Node3D = null
	var best_score := 0.25
	var best_point := Vector3.ZERO
	for h in space.intersect_shape(sq, 64):
		var o := owner_of(h.collider)
		if o == null:
			continue
		var p: Vector3 = _centre(h.collider)
		var to := p - from
		var away := p - chest
		var score := to.normalized().dot(dir) - Vector2(away.x, away.z).length() * 0.12
		if score > best_score and _near(chest, p) and o.interact_prompt(_player) != "":
			best = o
			best_score = score
			best_point = p
	if best and best.has_method("interact_at"):
		best.interact_at(best_point)
	return best


static func _centre(body: Node3D) -> Vector3:
	for c in body.get_children():
		if c is CollisionShape3D:
			return (c as CollisionShape3D).global_position
	return body.global_position


static func _near(chest: Vector3, p: Vector3) -> bool:
	return Vector2(p.x - chest.x, p.z - chest.z).length() < REACH and absf(p.y - chest.y) < 2.2


func _set_target(t: Node3D) -> void:
	if t == target and (t == null or is_instance_valid(target)):
		return
	for m in _lit:
		if is_instance_valid(m):
			m.material_overlay = null
	_lit.clear()
	target = t
	_held = 0.0
	if t:
		var v: Node3D = t.interact_visual() if t.has_method("interact_visual") else t
		if v and _player.seat == null:   # No glow round the boat one sits in.
			var meshes := v.find_children("*", "MeshInstance3D", true, false)
			if v is MeshInstance3D:
				meshes.append(v)
			for m: MeshInstance3D in meshes.slice(0, 16):
				m.material_overlay = _glow
				_lit.append(m)
