extends SceneTree
## godot --headless -s tests/region_dump.gd -- <out folder> [kind] [tier] [seed]   Draws expedition maps and checks what is on them.
func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var bad := 0
	for kind: String in ([a[1]] if a.size() > 1 and a[1] != "all" else Regions.all().keys()):
		var t := Time.get_ticks_msec()
		var tier := int(a[2]) if a.size() > 2 else 1
		var w := ExpeditionGenerator.new().generate({kind = kind, seed = int(a[3]) if a.size() > 3 else 5, tier = tier})
		var ms := Time.get_ticks_msec() - t
		var kinds := {}
		for p in w.pois:
			kinds[p.type] = kinds.get(p.type, 0) + 1
		var lo := INF
		var hi := -INF
		for i in w.height.size():
			if w.rim[i] < -40.0 and w.rim[i] > -900.0 and w.height[i] > 0.0:
				lo = minf(lo, w.height[i])
				hi = maxf(hi, w.height[i])
		print("%s  %d ms  heights %.0f..%.0f  lakes %d rivers %d bridges %d trails %d  %s" % [kind, ms, lo, hi, w.lakes.size(), w.rivers.size(), w.bridges.size(), w.roads.size(), kinds])
		if not w.pois.any(func(p: Dictionary) -> bool: return p.get("heart", false)) or w.pois.size() < 12:
			print("   MISSING heart or too few places")
			bad += 1
		var img := MapPainter.paint(w, 2048)
		for p in w.pois:
			var c := Color.RED if p.type == "arrival" else (Color.MAGENTA if p.has("heart") else (Color.CYAN if p.type == "lode" else Color.YELLOW))
			img.fill_rect(Rect2i(Vector2i(int((p.x + 4096.0) / 4.0) - 4, int((p.z + 4096.0) / 4.0) - 4), Vector2i(9, 9)), c)
		img.get_region(Rect2i(524, 524, 1000, 1000)).save_png("%s/%s_%d.png" % [a[0], kind, tier])
	quit(bad)
