class_name Property
extends Node3D
## Everything the player has built on their land.

signal changed

var game: Gameplay


func setup(g: Gameplay) -> void:
	game = g


func has(_effect: String) -> bool:
	return false


func built_count() -> int:
	return 0


func bustle(_p: Vector3) -> float:
	return 0.0


func morning(_day: int) -> void:
	pass


func to_dict() -> Dictionary:
	return {}


func from_dict(_d: Dictionary) -> void:
	pass
