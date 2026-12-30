class_name FlameLight
extends OmniLight3D
## Light of a candle, lantern or fire. Lights in the group "night_lights" get their strength from EnvironmentController instead.

var base := 1.0
var flicker := 0.1
var _t := randf() * 100.0


func _process(delta: float) -> void:
	if flicker <= 0.0:
		return
	_t += delta
	var f := 1.0 + flicker * (sin(_t * 9.1) * 0.45 + sin(_t * 14.7 + 1.3) * 0.35 + sin(_t * 23.0 + sin(_t * 3.1) * 2.0) * 0.35)
	if has_meta("energy"):
		light_energy = light_energy * lerpf(1.0, f, 0.5)
	else:
		light_energy = base * f
