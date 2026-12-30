class_name Pickup
extends StaticBody3D
## Goods lying in the world. Looks like the item, goes into the pack (or into the arms when it is huge).

signal taken

var stack: ItemStack
var game: Gameplay
var night_only := false
var hold := 0.0
var _model: Node3D
var _gone := false


static func create(owner_game: Gameplay, s: ItemStack, size := 1.0) -> Pickup:
	var p := Pickup.new()
	p.game = owner_game
	p.stack = s
	p.collision_layer = Hotspot.LAYER
	p.collision_mask = 0
	p.add_to_group("interactable")
	p._model = Items.model(s.id)
	p._model.scale = Vector3.ONE * size
	p.add_child(p._model)
	for m: MeshInstance3D in p._model.find_children("*", "MeshInstance3D", true, false):
		m.visibility_range_end = 75.0 if s.weight() < 5.0 else 160.0
		if s.def().weight < 0.5:
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var ball := SphereShape3D.new()
	ball.radius = 0.55 if s.def().two_handed else 0.32
	var cs := CollisionShape3D.new()
	cs.shape = ball
	cs.position.y = 0.2
	p.add_child(cs)
	return p


func interact_prompt(_player: Player) -> String:
	if _gone or not visible:
		return ""
	var d := stack.def()
	var n := " x%d" % stack.count if stack.count > 1 else ""
	var verb := "Mine" if hold > 0.0 else ("Lift" if d.two_handed else "Take")
	return "%s %s%s   %s kg" % [verb, stack.title(), n, String.num(stack.weight(), 1 if stack.weight() >= 1.0 else 2)]


func interact_hold() -> float:
	return hold


func interact(_player: Player) -> void:
	if _gone:
		return
	if stack.def().two_handed:
		if not game.lift(stack):
			return
		stack = stack.copy(0)
	else:
		var before := stack.count
		game.collect(stack)
		if stack.count == before:
			return
	if stack.count <= 0:
		_gone = true
		taken.emit()
		collision_layer = 0
		var t := create_tween().set_parallel()
		t.tween_property(self, "global_position", _player.global_position + Vector3(0, 1.1, 0), 0.16)
		t.tween_property(_model, "scale", Vector3.ONE * 0.2, 0.16)
		t.chain().tween_callback(queue_free)
