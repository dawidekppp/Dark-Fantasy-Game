class_name BeingClips
extends RefCounted
## Baked animations from Blender. Moving clips are exported with their natural speed in the name ("walk_140" = 1.4 m/s).

const ONCE: Array[String] = ["reach", "pickup", "nod", "refuse", "wave", "attack", "attack1", "attack2", "dodge", "hurt", "die", "howl", "roar", "rise", "land", "dive", "wake"]


## Renames clips to their plain names and sets looping. Clips are shared, so the work is done once per model.
## Returns clip name -> natural ground speed in m/s (0 when standing).
static func prepare(anim: AnimationPlayer) -> Dictionary[String, float]:
	var out: Dictionary[String, float] = {}
	var lib := anim.get_animation_library("")
	for n in lib.get_animation_list():
		var clip := lib.get_animation(n)
		if not clip.has_meta("speed"):
			var tail := String(n).get_slice("_", String(n).get_slice_count("_") - 1)
			var speed := float(tail) / 100.0 if tail.is_valid_int() else 0.0
			var short := String(n).trim_suffix("_" + tail) if speed > 0.0 else String(n)
			clip.set_meta("speed", speed)
			clip.loop_mode = Animation.LOOP_NONE if short in ONCE else Animation.LOOP_LINEAR
			if short != n:
				lib.rename_animation(n, short)
			n = short
		out[String(n)] = clip.get_meta("speed")
	return out
