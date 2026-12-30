extends Node
## Renders every item model to assets/icons/<id>.png, and a contact sheet to check them by eye.
##   xvfb-run godot --rendering-driver vulkan res://tests/bake_icons.tscn -- --windowed sheet=/tmp/icons.png [dir=res://assets/models/shop]

const SIZE := 160

func _ready() -> void:
	var sheet_path := ""
	var dir := "res://assets/models/items"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("sheet="):
			sheet_path = a.trim_prefix("sheet=")
		elif a.begins_with("dir="):
			dir = a.trim_prefix("dir=")
	var only := PackedStringArray()   # only=id,id bakes just those.
	for a in OS.get_cmdline_user_args():
		if a.begins_with("only="):
			only = a.trim_prefix("only=").split(",")
	var vp := SubViewport.new()
	vp.size = Vector2i(SIZE, SIZE) * 2
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.msaa_3d = Viewport.MSAA_4X
	add_child(vp)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.62, 0.64, 0.7)
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 0.95
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	for l: Array in [[Vector3(-0.9, 0.7, 0), 2.6, Color(1, 0.88, 0.7)], [Vector3(-0.35, -2.2, 0), 1.0, Color(0.6, 0.7, 1.0)]]:
		var s := DirectionalLight3D.new()
		s.rotation = l[0]
		s.light_energy = l[1]
		s.light_color = l[2]
		s.shadow_enabled = l[1] > 2.0
		vp.add_child(s)
	var cam := Camera3D.new()
	cam.fov = 24.0
	vp.add_child(cam)
	var files: Array[String] = []
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".glb") and (only.is_empty() or only.has(f.get_basename())):
			files.append(f.get_basename())
	const COLS := 14
	var sheet := Image.create(COLS * SIZE, ceili(files.size() / float(COLS)) * SIZE, false, Image.FORMAT_RGBA8)
	sheet.fill(Color(0.11, 0.10, 0.095))
	DirAccess.make_dir_recursive_absolute("res://assets/icons")
	for i in files.size():
		var n: Node3D = (load("%s/%s.glb" % [dir, files[i]]) as PackedScene).instantiate()
		MaterialLibrary.apply(n)
		vp.add_child(n)
		var box := AABB()
		for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
			var b := mi.transform * mi.get_aabb()
			box = b if box.size == Vector3.ZERO else box.merge(b)
		var r := box.size.length() * 0.5
		var dirv := Vector3(0.45, 0.62, 1.0).normalized()
		cam.near = r * 0.1
		cam.far = r * 20.0
		cam.look_at_from_position(box.get_center() + dirv * r * 4.35, box.get_center())
		for k in 2:
			await RenderingServer.frame_post_draw
		var img := vp.get_texture().get_image()
		img.convert(Image.FORMAT_RGBA8)
		img.resize(SIZE, SIZE, Image.INTERPOLATE_LANCZOS)
		if dir.ends_with("items"):
			img.save_png("res://assets/icons/%s.png" % files[i])
		sheet.blend_rect(img, Rect2i(0, 0, SIZE, SIZE), Vector2i(i % COLS, i / COLS) * SIZE)
		n.free()
	if sheet_path != "":
		sheet.save_png(sheet_path)
	print("baked %d: %s" % [files.size(), files])
	get_tree().quit()
