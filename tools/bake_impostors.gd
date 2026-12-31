extends SceneTree
## xvfb-run godot -s tools/bake_impostors.gd    Renders every tree into assets/textures/tree_atlas.png.
## `-- only=kapok_a,palm_a` bakes just those columns and keeps the rest of the picture.
## Colours are unlit albedo; the impostor shader adds lighting.
const W := 256
const H := 512

func _init() -> void:
	run.call_deferred()

func run() -> void:
	var ids := VegetationLibrary.TREE_IDS
	var atlas := Image.create_empty(W * ids.size(), H, false, Image.FORMAT_RGBA8)
	var only := PackedStringArray()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("only="):
			only = a.trim_prefix("only=").split(",")
	if not only.is_empty():
		var old := Image.load_from_file("res://assets/textures/tree_atlas.png")
		old.convert(Image.FORMAT_RGBA8)
		atlas.blit_rect(old, Rect2i(Vector2i.ZERO, old.get_size()), Vector2i.ZERO)
	RenderingServer.global_shader_parameter_set("wind_strength", 0.0)
	RenderingServer.global_shader_parameter_set("tree_mesh_distance", 1e6)
	var vp := SubViewport.new()
	vp.size = Vector2i(1024, 1024)
	vp.transparent_bg = true
	vp.own_world_3d = true
	vp.debug_draw = Viewport.DEBUG_DRAW_UNSHADED
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.keep_aspect = Camera3D.KEEP_HEIGHT
	vp.add_child(cam)
	for i in ids.size():
		if not only.is_empty() and not String(ids[i]) in only:
			continue
		var mi := MeshInstance3D.new()
		mi.mesh = VegetationLibrary.mesh(ids[i])
		vp.add_child(mi)
		var d: Dictionary = VegetationLibrary.TREES[ids[i]]
		var span := maxf(d.h, d.w)
		cam.size = span
		cam.position = Vector3(0, d.h * 0.5, 60)
		cam.far = 200.0
		for f in 4:
			await process_frame
		var img := vp.get_texture().get_image()
		img.convert(Image.FORMAT_RGBA8)
		var out := Image.create_empty(W, H, false, Image.FORMAT_RGBA8)
		for y in H:
			var v: float = 0.5 + (float(y) / H - 0.5) * d.h / span
			for x in W:
				var u: float = 0.5 + ((x + 0.5) / W - 0.5) * d.w / span
				out.set_pixel(x, y, img.get_pixel(clampi(int(u * 1024), 0, 1023), clampi(int(v * 1024), 0, 1023)))
		out.fix_alpha_edges()
		atlas.blit_rect(out, Rect2i(0, 0, W, H), Vector2i(i * W, 0))
		mi.free()
		print("baked ", ids[i])
	atlas.save_png("res://assets/textures/tree_atlas.png")
	quit()
