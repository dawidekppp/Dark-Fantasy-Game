class_name LegendBrain
extends CreatureBrain
## The great ones run their own play (Megalodon.live, Kraken.live). This only keeps the clock and the contract of the others.


func think(dt: float) -> void:
	_time += dt
	c.call("live", dt)


func on_hurt(_from: Node3D) -> void:
	pass


## The player is in the water or in a boat and can be got at.
func reachable() -> bool:
	var p := c.eco.player
	return p.health > 0.0 and c.eco.player_present and (p.seat is Boat or p.water_level - p.global_position.y > 1.2 and not SeaAir.inside(p.global_position))
