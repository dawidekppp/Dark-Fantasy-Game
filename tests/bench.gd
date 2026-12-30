extends Node
## godot --headless res://tests/bench.tscn    Times the streaming jobs on one thread.
func _ready() -> void:
	var w := WorldGenerator.new().generate(1)
	var t := TerrainStreamer.new()
	t.setup(w, null)
	var v := VegetationStreamer.new()
	v.setup(w, WorldChanges.new())
	var s := w.settlement
	_time("terrain patch 1 m", 5, func(i: int) -> void: t._build(Vector3i(0, int(s.x / 64) + i, int(s.z / 64))))
	_time("terrain patch 16 m", 5, func(i: int) -> void: t._build(Vector3i(4, i - 2, 0)))
	_time("tree tile 256 m", 5, func(i: int) -> void: v._build_tile(Vector2i(int(s.x / 256) + i, int(s.z / 256) - 6)))
	_time("chunk 64 m", 5, func(i: int) -> void: v._build_chunk(Vector2i(int(s.x / 64) + i, int(s.z / 64) - 20)))
	_time("grass 32 m", 5, func(i: int) -> void: v._build_grass(Vector2i(int(s.x / 32) + i, int(s.z / 32) + 3)))
	_time("height_at x1000", 3, func(i: int) -> void:
		for q in 1000: w.height_at(s.x + q, s.z + i))
	_time("build_textures", 1, func(_i: int) -> void: w.build_textures())
	_time("map 1024", 1, func(_i: int) -> void: MapPainter.paint(w, 1024))
	_time("water", 1, func(_i: int) -> void:
		var q := WaterSystem.new()
		q.setup(w, null)
		q.set_focus(s)
		q.free())
	t.free()
	v.free()
	get_tree().quit()

func _time(label: String, n: int, f: Callable) -> void:
	var a := Time.get_ticks_usec()
	for i in n:
		f.call(i)
	print("%-20s %8.2f ms" % [label, (Time.get_ticks_usec() - a) / 1000.0 / n])
