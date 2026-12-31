extends Node3D
## Contact sheet for models and animations.
##   xvfb-run godot --fixed-fps 30 --resolution 1400x700 res://tests/zoo.tscn -- --windowed out=/tmp/zoo.png look=player,villager:3 clip=walk t=0.2,0.5 yaw=30 dist=5 y=1
## look: player, <role>:<seed>, or creature:<id>. Every look is repeated for every t.

func _ready() -> void:
	var a := {out = "/tmp/zoo.png", lift = "0", look = "player", clip = "idle", t = "0", yaw = "25", dist = "4.5", y = "0.95", gap = "1.3", fov = "35", prop = "", pitch = "-5", rows = "1"}
	for s in OS.get_cmdline_user_args():
		if s.contains("="):
			a[s.get_slice("=", 0)] = s.get_slice("=", 1)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.42, 0.45, 0.48)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.6, 0.66, 0.75)
	env.environment.ambient_light_energy = 0.75
	env.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, 35, 0)
	sun.light_energy = 1.7
	sun.light_color = Color(1, 0.94, 0.85)
	sun.shadow_enabled = a.get("shadow", "1") == "1"
	sun.shadow_bias = float(a.get("bias", "0.1"))
	sun.directional_shadow_max_distance = float(a.get("sdist", "100"))
	add_child(sun)
	var floor_mesh := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(400, 400)
	floor_mesh.mesh = pm
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color(0.25, 0.25, 0.23)
	floor_mesh.material_override = fm
	add_child(floor_mesh)
	var items: Array[Array] = []
	for l: String in a.look.split(","):
		for c: String in a.clip.split(","):
			for t: String in a.t.split(","):
				items.append([l, c, float(t)])
	var gap := float(a.gap)
	var rows := int(a.rows)
	var cols := ceili(items.size() / float(rows))
	for i in items.size():
		var n := _make(items[i][0], items[i][1], items[i][2], a.prop)
		add_child(n)
		n.position = Vector3((i % cols - (cols - 1) * 0.5) * gap, float(a.lift), -(i / cols) * gap * 1.4)
		n.rotation.y = deg_to_rad(float(a.yaw))
	var cam := Camera3D.new()
	add_child(cam)
	cam.fov = float(a.fov)
	cam.rotation_degrees.x = float(a.pitch)
	cam.position = Vector3(0, float(a.y), 0) + cam.basis.z * float(a.dist)
	for i in 6:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(a.out)
	get_tree().quit()


func _make(look: String, clip: String, t: float, prop: String) -> Node3D:
	var root: Node3D
	if look.begins_with("creature:"):
		root = (load("res://assets/models/creatures/%s.glb" % look.get_slice(":", 1)) as PackedScene).instantiate()
		MaterialLibrary.apply(root)
		if root.find_child("Far", true, false):   # creature:<id>:far shows the light body for the distance.
			(root.find_child("Far", true, false) as Node3D).visible = look.ends_with(":far")
			(root.find_child("Body", true, false) as Node3D).visible = not look.ends_with(":far")
		for n: Array in [["Wings", clip in ["fly", "glide"]], ["Folded", not clip in ["fly", "glide"]]]:
			if root.find_child(n[0], true, false):
				(root.find_child(n[0], true, false) as Node3D).visible = n[1]
	else:
		var props: Array[String] = []
		if prop != "":
			props.append("Prop_" + prop)
		root = PersonLook.build(PersonLook.player() if look == "player" else PersonLook.random(int(look.get_slice(":", 1)), StringName(look.get_slice(":", 0))), props)
		for mi: Node3D in root.find_children("Prop_*", "MeshInstance3D", true, false):
			mi.visible = true
	var ap: AnimationPlayer = root.find_children("*", "AnimationPlayer", true, false)[0]
	var speeds := BeingClips.prepare(ap)
	if not speeds.has(clip):
		print("no clip ", clip, " in ", speeds)
		return root
	ap.play(clip)
	ap.seek(t * ap.get_animation(clip).length, true)
	ap.pause()
	return root
