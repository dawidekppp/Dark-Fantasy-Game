extends Node
## godot --headless res://tests/check_lands.tscn -- [seeds=2] [verbose=1]
## Generates many expedition lands without showing them, and measures bridges and which places turned up.


func _ready() -> void:
	var a := {seeds = "2", verbose = "0", kinds = ""}
	for s in OS.get_cmdline_user_args():
		a[s.get_slice("=", 0)] = s.get_slice("=", 1)
	var bad := 0
	var all := 0
	var places := {}
	for i in int(a.seeds):
		for kind: String in Regions.all():
			if a.kinds != "" and not kind in a.kinds.split(","):
				continue
			var place := {kind = kind, tier = [2, 1, 3][i % 3], seed = [7, 12, 21, 33, 48, 77][i % 6], hours = 1.0, name = kind}
			var w := ExpeditionGenerator.new().generate(place)
			for p in w.pois:
				places[p.type] = int(places.get(p.type, 0)) + 1
			for b in w.bridges:
				var d := Vector2(sin(b.rot), cos(b.rot))
				var line := ""
				var ends := [0.0, 0.0]
				for k in 2:
					var s := 1.0 if k == 1 else -1.0
					var t := 2.0
					while t < 24.0 and w.height_at(b.x + d.x * s * t, b.z + d.y * s * t) < b.level + 1.25:
						t += 0.5
					ends[k] = t
				for t in range(-24, 25, 4):
					line += "%5.1f" % (w.height_at(b.x + d.x * t, b.z + d.y * t) - b.level)
				var ok: bool = ends[0] < 23.5 and ends[1] < 23.5
				all += 1
				bad += 0 if ok else 1
				if not ok or a.verbose == "1":
					print("%s %s t%d s%d len %.0f ends %.1f %.1f river %.1f | %s" % ["ok " if ok else "BAD", kind, place.tier, place.seed, b.length, ends[0], ends[1], w.river_at(b.x, b.z).z, line])
	print(places)
	print("bridges %d, too low at an end %d" % [all, bad])
	print("RESULT %d failures" % bad)
	get_tree().quit(bad)
