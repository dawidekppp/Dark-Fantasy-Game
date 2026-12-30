class_name ExpeditionRun
extends Node3D
## One stay in an expedition region: arrival, defeat, state to save. Child of World while the player is away.
## Stub from the home side; the expedition systems fill it in.

var world: World
var place := {}


func setup(w: World) -> void:
	world = w
	place = Session.place


## Where the player appears: x, z of the arrival camp.
func spawn_point() -> Vector3:
	var s := world.data.settlement
	return Vector3(s.x, world.data.height_at(s.x, s.z) + 0.3, s.z)


func spawn_yaw() -> float:
	return world.data.settlement_rot + PI


func welcome() -> void:
	world.hud.toast(place.get("name", "Unknown land"))


## The player was defeated. Runs behind a black screen.
func on_died() -> void:
	Session.return_home({fell = true})


func to_dict() -> Dictionary:
	return {}


func from_dict(_d: Dictionary) -> void:
	pass
