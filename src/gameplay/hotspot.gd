class_name Hotspot
extends StaticBody3D
## Something the player can use. Follows the shared interaction contract:
##   in group "interactable", interact_prompt(player) -> String (empty = nothing to do), interact(player).
## Optional parts: interact_alt_prompt / interact_alt for the second key, interact_hold for actions that take time,
## interact_at(point) to learn which part is looked at, interact_visual for the node that lights up.

const LAYER := 8

var prompt := Callable()          ## func() -> String
var action := Callable()          ## func() -> void
var alt_prompt := Callable()
var alt_action := Callable()
var aim := Callable()             ## func(global point: Vector3) -> void
var visual: Node3D
var hold := 0.0
var repeat := false               ## Keeps going while the key is held.
var tool := ""                    ## Clip the player shows while the key is held.


func _init(size := Vector3.ONE, centre := Vector3.ZERO) -> void:
	collision_layer = LAYER
	collision_mask = 0
	add_to_group("interactable")
	var b := BoxShape3D.new()
	b.size = size
	var cs := CollisionShape3D.new()
	cs.shape = b
	cs.position = centre
	add_child(cs)


static func make(parent: Node3D, size: Vector3, centre: Vector3, what: Callable, does: Callable, shown: Node3D = null) -> Hotspot:
	var h := Hotspot.new(size, centre)
	h.prompt = what
	h.action = does
	h.visual = shown
	parent.add_child(h)
	return h


func interact_prompt(_player: Player) -> String:
	return prompt.call() if prompt.is_valid() else ""


func interact(_player: Player) -> void:
	if action.is_valid():
		action.call()


func interact_alt_prompt(_player: Player) -> String:
	return alt_prompt.call() if alt_prompt.is_valid() else ""


func interact_alt(_player: Player) -> void:
	if alt_action.is_valid():
		alt_action.call()


func interact_at(point: Vector3) -> void:
	if aim.is_valid():
		aim.call(point)


func interact_hold() -> float:
	return hold


func interact_visual() -> Node3D:
	return visual
