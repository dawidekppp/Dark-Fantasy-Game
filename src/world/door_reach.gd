class_name DoorReach
extends CanvasLayer
## Lets the player open doors with the interact key and shows the prompt.
## Stands in for the full Interactor of the shop work: it removes itself as soon as that class exists in the project.

const REACH := 2.5
var _label := UiKit.shadowed(UiKit.label("", 22, UiKit.BONE))
var _door: Door


func _ready() -> void:
	if ProjectSettings.get_global_class_list().any(func(c: Dictionary) -> bool: return c["class"] == &"Interactor"):
		queue_free()
		return
	_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_label.offset_top = -170.0
	_label.theme = UiKit.theme()
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_label)


func _physics_process(_delta: float) -> void:
	_door = null
	var player := get_tree().get_first_node_in_group("player") as Player
	var cam := get_viewport().get_camera_3d()
	if player and cam and player.controls_enabled and player.health > 0.0:
		var ahead := Vector2(-cam.global_basis.z.x, -cam.global_basis.z.z).normalized()
		var best := REACH
		for d: Door in get_tree().get_nodes_in_group("doors"):
			var to := d._middle() - player.global_position
			var flat := Vector2(to.x, to.z)
			if absf(to.y) < 2.4 and flat.length() < best and (flat.length() < 0.7 or flat.normalized().dot(ahead) > 0.25):
				best = flat.length()
				_door = d
	_label.text = "[E]  %s" % _door.interact_prompt(player) if _door else ""


func _unhandled_input(event: InputEvent) -> void:
	if _door and event.is_action_pressed("interact") and not event.is_echo():
		_door.interact(get_tree().get_first_node_in_group("player"))
		get_viewport().set_input_as_handled()
