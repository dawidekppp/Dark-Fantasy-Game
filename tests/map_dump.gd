extends SceneTree
## godot --headless -s tests/map_dump.gd -- <seed> <out.png>   Renders the macro map of a seed for quick review.
func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var t := Time.get_ticks_msec()
	var w := WorldGenerator.new().generate(int(a[0]), func(f: float, m: String) -> void: print("%5d ms  %3d%%  %s" % [Time.get_ticks_msec() - t, f * 100, m]))
	var kinds := {}
	for p in w.pois:
		kinds[p.type] = kinds.get(p.type, 0) + 1
	var km := 0.0
	for r in w.roads:
		for i in r.size() - 1:
			km += r[i].distance_to(r[i + 1]) / 1000.0
	print("roads %d (%.1f km)  bridges %d  places %s" % [w.roads.size(), km, w.bridges.size(), kinds])
	print("lakes %d  rivers %d  pois %d  settlement %s" % [w.lakes.size(), w.rivers.size(), w.pois.size(), w.settlement])
	var img := MapPainter.paint(w, 1024)
	for p in w.pois:
		img.fill_rect(Rect2i(Vector2i(int((p.x + 4096.0) / 8.0) - 2, int((p.z + 4096.0) / 8.0) - 2), Vector2i(5, 5)), Color.RED if p.type == "settlement" else Color.YELLOW)
	img.save_png(a[1])
	quit()
