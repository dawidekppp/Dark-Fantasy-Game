extends SceneTree
## godot --headless -s tests/map_dump.gd -- <seed> <out.png>   Renders the macro map of a seed for quick review.
func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var t := Time.get_ticks_msec()
	var w := WorldGenerator.new().generate(int(a[0]), func(f: float, m: String) -> void: print("%5d ms  %3d%%  %s" % [Time.get_ticks_msec() - t, f * 100, m]))
	print("lakes %d  rivers %d  pois %d  settlement %s" % [w.lakes.size(), w.rivers.size(), w.pois.size(), w.settlement])
	MapPainter.paint(w, 1024).save_png(a[1])
	quit()
