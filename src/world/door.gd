class_name Door
extends StaticBody3D
## A hinged door. Players use it through interact(), villagers through open_for(). The leaf always swings away from whoever opens it.

const SWING := 1.75            ## Radians when open.
const CLEARANCE := 1.5         ## Nobody may stand this close to the doorway when it closes by itself.
var is_open := false
var width := 1.14
var partner: Door              ## Second leaf of a double door.
var _side := 1.0               ## +1: the leaf extends along local +X from the hinge.
var _rest := 0.0
var _for: Node3D               ## Villager the door waits for.
var _timer := 0.0
var _tween: Tween
var _sound := AudioStreamPlayer3D.new()


## Replaces a door socket with a working door.
static func hang(socket: Node3D, id: StringName) -> Door:
	var d := Door.new()
	var mirrored := socket.transform.basis.determinant() < 0.0
	d._side = -1.0 if mirrored else 1.0
	d._rest = atan2(socket.transform.basis.z.x, socket.transform.basis.z.z)
	d.position = socket.position
	d.rotation.y = d._rest
	socket.get_parent().add_child(d)
	var leaf: Node3D = (load(ModelSpawner.path_of(id)) as PackedScene).instantiate()
	MaterialLibrary.apply(leaf)
	if mirrored:
		leaf.rotation.y = PI
	d.add_child(leaf)
	var box := AABB()
	for mi: MeshInstance3D in leaf.find_children("*", "MeshInstance3D", true, false):
		mi.visibility_range_end = 260.0
		box = mi.get_aabb()
	d.width = box.end.x
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(d.width, box.size.y, 0.09)
	cs.shape = shape
	cs.position = Vector3(d._side * d.width * 0.5, box.get_center().y, 0)
	d.add_child(cs)
	d.collision_layer = 1 | Hotspot.LAYER
	d.add_to_group("interactable")
	d.add_to_group("doors")
	d._sound.bus = "Ambience"
	d._sound.unit_size = 3.0
	d._sound.max_distance = 30.0
	d.add_child(d._sound)
	if id == &"door_barn":
		for other: Node in socket.get_parent().get_children():
			if other is Door and other != d and other.position.distance_to(d.position) < 3.4:
				d.partner = other
				other.partner = d
	d.set_process(false)
	return d


func interact_prompt(_player: Node3D) -> String:
	return "Close door" if is_open else "Open door"


func interact(player: Node3D) -> void:
	_for = null
	if is_open:
		close()
	else:
		open_from(player.global_position)


## A villager passes through: opens now and closes once they have moved on.
func open_for(who: Node3D) -> void:
	_for = who
	_timer = 0.0
	set_process(true)
	if not is_open:
		open_from(who.global_position)


func open_from(p: Vector3) -> void:
	_move(true, p)
	if partner and not partner.is_open:
		partner._move(true, p)


func close() -> void:
	_move(false, Vector3.ZERO)
	if partner and partner.is_open:
		partner._move(false, Vector3.ZERO)


func _middle() -> Vector3:
	return get_parent_node_3d().to_global(position + Vector3(cos(_rest), 0, -sin(_rest)) * _side * width * 0.5)


func _move(open: bool, p: Vector3) -> void:
	is_open = open
	var angle := _rest
	if open:
		var local := get_parent_node_3d().to_local(p) - position
		var front := 1.0 if local.rotated(Vector3.UP, -_rest).z > 0.0 else -1.0
		angle += SWING * front * _side
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(self, "rotation:y", angle, 0.75).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_sound.stream = load("res://assets/audio/door_%s.wav" % ("open" if open else "close"))
	_sound.pitch_scale = randf_range(0.9, 1.1)
	_sound.play()


func _process(delta: float) -> void:
	if _for == null or not is_instance_valid(_for) or not is_open:
		set_process(false)
		return
	_timer += delta
	if _timer < 1.6 or _for.global_position.distance_to(_middle()) < CLEARANCE:
		return
	for b: Node3D in get_tree().get_nodes_in_group("player"):
		if b.global_position.distance_to(_middle()) < CLEARANCE:
			return
	_for = null
	close()
