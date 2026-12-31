class_name HomeYard
extends RefCounted
## What already stands on the player's land when the game begins: the well, a few things by the hut, old fence along the
## road, and the signpost where expeditions start. Everything else is built by the player (Property).
## Coordinates are metres from the middle of the yard. The shop stands at (0, -19) and looks south to the road.

const SIGN := Vector2(6.2, 7.6)        ## WYRUSZ.
const BOARD := Vector2(-6.0, 7.2)      ## Notices from people who pass.
const PLANS := Vector2(8.2, -11.0)     ## Table with the plans of the property.
const WELL := Vector2(-9.5, -9.0)
const BLOCK := Vector2(9.6, -16.5)     ## Chopping block.

var _b: PlaceBuilder


func _init(builder: PlaceBuilder) -> void:
	_b = builder


static func to_world(w: WorldData, p: Vector2) -> Vector3:
	var v := Vector2(w.settlement.x, w.settlement.z) + p.rotated(-w.settlement_rot)
	return Vector3(v.x, w.height_at(v.x, v.y), v.y)


static func spawn_point(w: WorldData) -> Vector3:
	return to_world(w, Vector2(1.2, -3.0)) + Vector3(0, 0.3, 0)


## Beside the signpost, for somebody who comes home.
static func sign_point(w: WorldData) -> Vector3:
	return to_world(w, SIGN + Vector2(-2.4, -0.4)) + Vector3(0, 0.3, 0)


func build() -> void:
	_b.put_now(&"well", WELL.x, WELL.y, 0.3)
	_b.put_now(&"signpost", SIGN.x, SIGN.y, -0.35)
	_b.put_now(&"notice", BOARD.x, BOARD.y, 0.25)
	_b.put_now(&"works_board", PLANS.x, PLANS.y, -0.5)
	_b.put(&"chopping", BLOCK.x, BLOCK.y, 0.8)
	_b.put(&"woodpile", 11.6, -19.4, -PI * 0.5)
	_b.put(&"bucket_a", WELL.x + 1.5, WELL.y + 0.7, 0.0)
	_b.put(&"barrel_a", 3.6, -14.9, 0.4)
	_b.put(&"stool_a", 7.0, -9.6, 1.0)
	# What is left of the fence somebody once put along the road.
	var rails := []
	for x: float in [-27.0, -23.9, -17.6, -14.5, 14.8, 21.0, 24.1]:
		rails.append([x, 7.7, 0.03 * signf(x)])
	_b.many(&"fence_rail", rails, 260.0)
	_b.put(&"fence_broken", -20.7, 7.8, 0.1)
	_b.put(&"fence_broken", 17.9, 7.6, -0.08)
	_b.put(&"wheel_a", -13.2, 6.9, 0.5)
	for t: Array in [[&"oak_b", -21.0, -27.0, 0.75], [&"birch_a", 23.5, -23.0, 0.65], [&"maple_a", -29.0, -2.0, 0.6]]:
		_b.put(t[0], t[1], t[2], _b.rng.randf() * TAU, {size = t[3], reach = 1400.0})
	for t: Array in [[&"rock_b", 25.0, -8.0, 0.5], [&"boulder_a", -26.0, -15.0, 0.6], [&"stump_a", 18.5, -28.5, 0.9], [&"log_a", 21.0, -31.0, 0.8]]:
		_b.put(t[0], t[1], t[2], _b.rng.randf() * TAU, {size = t[3]})
