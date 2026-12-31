extends Node
## Takes screenshots of the running game. Usage:
##   xvfb-run godot --fixed-fps 30 res://tests/capture.tscn -- --windowed --no-capture seed=1 out=/tmp/shots "shot=name;at=biome:3;yaw=0.5;pitch=-0.1;hour=12;weather=clear"
## `beasts=wolf*3@2,8+deer*2@-5,12` places groups (metres right, metres ahead), `act=attack` swings the sword.
## `omen=red` is a strange sky, `new=barrow` a place of that kind.
## `at` accepts settlement, biome:<id>, poi:<type>, river, lake, shore or x,z.

var world: World
var _filled := false

func _ready() -> void:
	var out := "/tmp/shots"
	var shots: Array[Dictionary] = []
	Session.slot = 99
	for a in OS.get_cmdline_user_args():
		if a.begins_with("seed="):
			Session.world_seed = int(a.trim_prefix("seed="))
		elif a.begins_with("out="):
			out = a.trim_prefix("out=")
		elif a.begins_with("shot="):
			var d := {}
			for kv in a.split(";"):
				d[kv.get_slice("=", 0)] = kv.get_slice("=", 1)
			shots.append(d)
		elif a.begins_with("region="):   # region=swamp:2 opens an expedition of that depth.
			var r := a.trim_prefix("region=")
			Session.place = {kind = r.get_slice(":", 0), tier = maxi(int(r.get_slice(":", 1)), 1), seed = Session.world_seed, hours = 1.0, name = Regions.of(r.get_slice(":", 0)).names[0], legend = r.get_slice(":", 2)}
			Session.save_data = {seed = 1, playtime = 0.0, day = 1, hour = 10.0, weather = "clear", carried = {}, home = {}}
			Session.arriving = true
	for a in OS.get_cmdline_user_args():
		if a.begins_with("giant="):   # giant=cragback makes sure one lives there. Shots: at=giant:40:20 (metres, degrees off its nose), pose=roar:0.5
			Session.place.giant = a.trim_prefix("giant=")
	Settings.values.fullscreen = false
	Settings.values.preset = 2
	for a in OS.get_cmdline_user_args():
		if a.begins_with("quality="):
			Settings.values.preset = int(a.trim_prefix("quality=")) + 1
	DirAccess.make_dir_recursive_absolute(out)
	get_viewport().disable_3d = true   # Software rendering is slow: only draw 3D for frames that are saved.
	world = (load(Session.WORLD) as PackedScene).instantiate()
	add_child(world)
	while not world.ready_to_play:
		await get_tree().process_frame
		get_viewport().disable_3d = true
	JobQueue.hurry = true
	print("world ready after %d ms" % Time.get_ticks_msec())
	for s in shots:
		await _shoot(s, out)
	SaveManager.erase(99)
	get_tree().quit()


## built=sawmill@20,-5,90+cottage_a@-20,3,45,0.5    x, z, degrees, progress
func _raise(e: String) -> void:
	var prop := world.gameplay.property
	var n := e.get_slice("@", 1).split_floats(",")
	var why := prop.blocked(e.get_slice("@", 0), Vector2(n[0], n[1]), deg_to_rad(n[2]))
	if why != "":
		print("cannot place ", e, ": ", why)
	var s := prop._add(e.get_slice("@", 0), prop._next, Vector2(n[0], n[1]), deg_to_rad(n[2]), n[3] if n.size() > 3 else 1.0)
	prop._next += 1
	if n.size() > 4:
		s.level = int(n[4])
		s._put_up()
	prop._clear_ground(s)
	prop._take_up(s)


func _shoot(s: Dictionary, out: String) -> void:
	var w := world.data
	if s.has("new"):   # new=barrow puts such a place where a rich spot is, whatever the land has.
		var lodes := w.pois.filter(func(q: Dictionary) -> bool: return q.type == "lode" and w.normal_at(q.x, q.z, 12.0).y > 0.97)
		var l: Dictionary = lodes[hash(s.new) % lodes.size()]
		w.pois.push_front({id = "new_" + s.new, type = s.new, name = s.new, x = l.x, z = l.z, rot = w.fall_line(l.x, l.z) if w.has_method("fall_line") else 0.0, item = "star_iron", pieces = [1, 1], amount = 2})
		s.at = "poi:" + s.new
	world.env.omen = StringName(s.get("omen", ""))
	if s.has("pose") or String(s.get("at", "")).begins_with("giant"):
		for g in world.creatures.giants.list:
			g.set_physics_process(false)
			if s.has("leg"):   # Any stop of its round.
				g.place(Vector3(g.route[int(s.leg)].x, w.height_at(g.route[int(s.leg)].x, g.route[int(s.leg)].z), g.route[int(s.leg)].z), float(s.get("gyaw", "0")))
			g.bury(false)
	var p := _find(s.get("at", "settlement"), w)
	if s.has("dx"):
		p += Vector2(float(s.dx), float(s.get("dz", "0")))
	var turn := 0.0
	if s.has("lx"):   # Offset and yaw in the space of the settlement or place: lx, lz, lyaw (0 looks along local -Z).
		var where: Dictionary = w.pois[0]
		for q in w.pois:
			if s.at == "poi:" + q.type:
				where = q
				break
		turn = where.rot
		p = Vector2(where.x, where.z) + Vector2(float(s.lx), float(s.lz)).rotated(-turn)
		s.yaw = str(turn + float(s.get("lyaw", "0")))
	if String(s.get("at", "")).begins_with("giant") and not s.has("yaw"):
		s.toward = "giant"
	if s.has("toward"):   # Look at another spot: toward=heart
		var t := _find(s.toward, w) - p
		s.yaw = str(atan2(t.x, t.y) + PI + float(s.get("off", "0")))
	var y := w.height_at(p.x, p.y)
	var level := w.water_level_at(p.x, p.y, y)
	world.player.set_physics_process(false)
	if String(s.get("at", "")).begins_with("shop:"):
		y = world.gameplay.shop.global_position.y + ShopLayout.F
	world.player.teleport(Vector3(p.x, maxf(y, level - 1.3) + 0.05 + float(s.get("up", "0")), p.y), float(s.get("face", s.get("yaw", "0"))) + PI)
	if s.has("dive"):   # dive=3: that many metres above the sea floor; level=-1.3: that far under the surface
		world.player.global_position.y = y + float(s.dive)
	if s.has("level"):
		world.player.global_position.y = float(s.level)
	world.rig.yaw = float(s.get("yaw", "0"))
	world.rig.pitch = float(s.get("pitch", "-0.08"))
	world.rig._wanted = float(s.get("dist", "4.6"))
	world.rig.distance = world.rig._wanted
	world.rig.snap()
	world.env.frozen_time = true
	world.env.hour = float(s.get("hour", "13"))
	world.env._mood_ready = false
	Settings.values.brightness = float(s.get("brightness", "1"))
	world.env._apply_quality()
	world._biome = w.biome_at(p.x, p.y)
	world._focus_all()
	world.env.set_focus(Vector3(p.x, y + 2.0, p.y), Biomes.of(world._biome), false)
	world.env.set_weather(StringName(s.get("weather", "clear")), true)
	world.hud.visible = s.has("hud")
	world.player.visible = not s.has("noplayer")
	world.player.set_lantern(s.has("lantern"))
	await world.wait_until_settled()
	world.player.set_physics_process(not s.has("up") and not s.has("dive") and not s.has("level"))
	if s.has("beasts"):   # beasts=wolf*3@6,9 puts a group 6 m right and 9 m ahead of the camera.
		world.creatures.clear()
		world.creatures._timer = 1e9
		world.creatures.player_present = s.has("aware")
		for g: String in String(s.beasts).split("+"):
			var o := g.get_slice("@", 1).split(",")
			var side := Basis(Vector3.UP, world.rig.yaw) * Vector3(float(o[0]), 0, -float(o[1]))
			world.creatures.spawn_group(Species.of(StringName(g.get_slice("*", 0))), world.player.global_position + side, int(g.get_slice("@", 0).get_slice("*", 1)))
	if s.has("shoal"):   # shoal=redfin+sprat: schools in front of the camera
		for i in String(s.shoal).split("+").size():
			world.ocean.shoals.add(String(s.shoal).split("+")[i], world.player.global_position + Basis(Vector3.UP, world.rig.yaw) * Vector3(i * 5.0 - 4.0, 1.5 + i, -7.0 - i * 3.0))
	if s.has("boat"):
		var b := world.gameplay.boats.fetch("boat_shore")
		b.global_position = Vector3(p.x, 0, p.y)
		b.rotation.y = float(s.get("yaw", "0")) + PI + float(s.boat)
		b._use()
	if s.has("legend"):   # legend=14: calls the legend of this sea and waits that many seconds; mood=6 sets one
		world.ocean.fate = ""
		var l := world.ocean.call_up(world.player.global_position)
		for i in int(float(s.legend) * 30.0):
			if world.player.seat == null:
				world.player.global_position = Vector3(p.x, float(s.get("level", "-1.32")), p.y)
			await get_tree().process_frame
		if s.has("mood"):
			l.feel(int(s.mood))
		if s.has("put"):   # put=x,y,z,yaw relative to the camera's direction
			var n := String(s.put).split_floats(",")
			l.global_position = world.player.global_position * Vector3(1, 0, 1) + Basis(Vector3.UP, world.rig.yaw) * Vector3(n[0], n[1], -n[2])
			l.yaw = world.rig.yaw + n[3]
	if s.has("act"):
		world.player.combat.call(s.act)
	if s.has("demo"):
		_works_demo()
	if s.has("stock"):
		_stock(int(s.stock))
	if s.has("known"):   # Pretend the player has seen the world.
		for poi in w.pois:
			if hash(poi.id) % 3 > 0:
				world.places.found[poi.id] = true
			else:
				world.gameplay.chart.heard[poi.id] = true
		world.world_map.reveal_around(Vector2(500, 300), 2900.0)
		world.gameplay.chart.track_place(w.pois[9].id)
		world.gameplay.contracts.morning(1)
		for c in world.gameplay.contracts.offers.slice(0, 2):
			world.gameplay.contracts.take(c)
		world.gameplay.beasts = {wolf = 3, boar = 2, deer = 1}
		for k: String in ["wolf", "boar", "deer", "raven", "hollow"]:
			world.gameplay.seen_beasts[k] = true
	for id: String in String(s.get("built", "")).split("+", false):
		_raise(id)
	if s.has("tier") or s.has("rooms"):   # tier=1 rooms=north+west furniture=shelf@-9.3,1.2,1+...
		world.gameplay.book.tier = int(s.get("tier", "0"))
		world.gameplay.shop.furnishing.grow(int(s.get("tier", "0")))
		for r in String(s.get("rooms", "")).split("+", false):
			world.gameplay.shop.furnishing.add_room(r)
		world.gameplay.book.money = 5000
		world.gameplay.book.reputation = 200.0
		world.gameplay.property.yard.add(ItemStack.make(&"plank", 80, 0.5))
		world.gameplay.shop.storage.max_bulk = 900.0
		world.gameplay.shop.storage.add(ItemStack.make(&"plank", 40, 0.5))
		for e in String(s.get("furniture", "")).split("+", false):
			if e.ends_with("@auto"):   # Wherever there is room.
				print(e, " ", _anywhere(e.get_slice("@", 0)))
				continue
			var n := e.get_slice("@", 1).split_floats(",")
			print(e, " ", world.gameplay.shop.furnishing.add(e.get_slice("@", 0), Vector2(n[0], n[1]), int(n[2]), int(n[3]) if n.size() > 3 else 0))
		world.gameplay.shop.rebuild()
	if s.has("built"):
		world.gameplay.property.changed.emit()
		await get_tree().create_timer(0.6).timeout
		await world.wait_until_settled()
	if s.has("pose") and world.creatures.giants:
		var g := world.creatures.giants.list[0]
		print("giant ", g.global_position, " player ", world.player.global_position, " ground ", w.height_at(g.global_position.x, g.global_position.z), " shown ", g._model.is_visible_in_tree(), g._meshes.map(func(m: MeshInstance3D) -> String: return "%s %.0f-%.0f" % [m.name, m.visibility_range_begin, m.visibility_range_end]))
		g.set_physics_process(false)
		g.bury(false)
		var clip := String(s.pose).get_slice(":", 0)
		world.creatures.night = world.env.is_night()
		g._anim.play(clip, 0.0)
		g._once = "pose"
		g._animate(9.0)
		g._anim.seek(g._anim.get_animation(clip).length * float(String(s.pose).get_slice(":", 1)), true)
		if clip in ["rise", "attack"]:
			g.puff(g.global_position + g.forward() * (0.0 if g.is_worm() else g.def.radius + 7.0), 3.0)
	if s.has("dead"):   # The carcass of the giant, with its cuts.
		var body := world.creatures.giants.list[0]
		body.plan.cuts = body._portions()
		world.creatures.giants.list[0].lie_dead()
	if s.has("swarm"):   # swarm=butterfly: insects two metres in front of the player
		for sw: Node in world.get_children().filter(func(n: Node) -> bool: return n is Swarms):
			var m: MultiMeshInstance3D = (sw as Swarms)._make(s.swarm)
			sw.add_child(m)
			m.global_position = w.ground(world.player.global_position + Basis(Vector3.UP, world.rig.yaw) * Vector3(0.8, 0, -3.0))
			m.set_meta("amount", 1.0)
			m.set_instance_shader_parameter("amount", 1.0)
			(sw as Swarms)._swarms.append(m)
	if s.has("rich"):   # Late in a game: every region open, coins in the box.
		world.gameplay.book.money = 9000
		world.gameplay.journeys.trips = 30
		world.gameplay.journeys.provisions.assign(["guide", "tracker"])
	for i in int(s.get("wait", "30")):
		if s.has("walk"):
			Input.action_press("move_forward")
			if s.walk == "2":
				Input.action_press("sprint")
		await get_tree().process_frame
	if s.has("map"):
		world.toggle_map()
	var free: Camera3D = null
	if s.has("trade"):
		world.gameplay.ui.open_trade(world.gameplay.outposts.all.values()[0], Villager.create(5, "trader"))
	if s.has("wagon"):   # The window at the wagon, with some goods.
		for id: String in ["log", "venison", "chanterelle", "resin", "honeycomb", "iron_ore", "silver_ring", "idol", "old_coin"]:
			world.gameplay.pack.add(ItemStack.make(StringName(id), 3, 0.6))
		world.away.open_wagon()
	if s.has("ui"):
		world.hud.visible = true
		world.gameplay.ui.call("open_" + String(s.ui).get_slice(":", 0), _ui_arg(String(s.ui))) if String(s.ui).contains(":") else world.gameplay.ui.call("open_" + String(s.ui))
		if s.has("page"):
			world.gameplay.ui.panel.page = s.page
			world.gameplay.ui.panel.refresh()
		if world.gameplay.ui.panel and world.gameplay.ui.panel.card and world.gameplay.pack.stacks.size() > 2:
			world.gameplay.ui.panel.card.show_stack(world.gameplay.pack.stacks[2], world.gameplay)
		if world.gameplay.ui.station:
			var st := world.gameplay.ui.station as StationView
			if st and st.chopping:
				st.chopping.add(ItemStack.make(&"carrot", 3, 0.6), world.gameplay.pack)
				st.chopping.blade_x = st.chopping.marks[1]
				st.chopping.cut()
			if world.gameplay.ui.station is CraftView:
				var v := world.gameplay.ui.station as CraftView
				v.begin(v.place.available()[int(s.get("craft", "0"))])
				v.hands.progress = float(s.get("progress", "0.4"))
				v.hands.heat = 0.8
			if world.gameplay.ui.station is AlchemyView:
				var v := world.gameplay.ui.station as AlchemyView
				v.mortar = ItemStack.make(&"nettle", 3, 0.6)
				v.grind(1.6)
			for i in 60:
				await get_tree().process_frame
	if s.has("ghost"):   # ghost=sawmill@17,-1.5,-20 in the planning view
		var inside := world.gameplay.ui.station as FurnishView
		var v := world.gameplay.ui.station as BuildView
		var n := String(s.ghost).get_slice("@", 1).split_floats(",")
		world.gameplay.set_meta("fixed_ghost", true)
		world.gameplay.book.money = 900
		for id: StringName in [&"log", &"nails", &"plank", &"clay"]:
			for i in 4:
				world.gameplay.property.yard.add(ItemStack.make(id, 10, 0.5))
		if inside:
			inside.choose(String(s.ghost).get_slice("@", 0))
			inside.at = Vector2(n[0], n[1])
			inside.turn = int(n[2])
			inside.refresh()
			inside._update_ghost()
			for i in 3:
				await get_tree().process_frame
		else:
			v.choose(String(s.ghost).get_slice("@", 0))
			v.at = Vector2(n[0], n[1])
			v.yaw = deg_to_rad(n[2])
			v._update_ghost()
			v.refresh()
	if s.has("people"):   # people=x,z,yaw,aim+...: travellers standing in shop coordinates
		var i := 0
		for e in String(s.people).split("+"):
			var n := e.split_floats(",")
			var b := Villager.create(40 + i * 7, &"villager" if i % 2 == 0 else &"traveller")
			world.add_child(b)
			b.data = w
			b.place(w.ground(world.gameplay.shop.to_global(Vector3(n[0], 0, n[1]))), deg_to_rad(n[2]))
			i += 1
		for k in 20:
			await get_tree().process_frame
	world.gameplay.ui.visible = s.has("hud") or s.has("ui") or s.has("trade") or s.has("wagon")
	if s.has("cam"):   # Free camera in shop coordinates: cam=x,y,z,tx,ty,tz
		var c: PackedFloat64Array = String(s.cam).split_floats(",")
		free = Camera3D.new()
		free.fov = float(s.get("fov", "65"))
		free.far = 9000.0
		world.gameplay.shop.add_child(free)
		free.transform = Transform3D(Basis.IDENTITY, Vector3(c[0], c[1], c[2])).looking_at(Vector3(c[3], c[4], c[5]))
		free.make_current()
	if s.has("see"):   # see=stove: from in front of that piece of furniture, away=metres
		for q: Dictionary in world.gameplay.shop.furnishing.pieces:
			if q.kind == s.see:
				var f := Furnishing.front(q)
				var far := float(s.get("away", "1.9"))
				free = Camera3D.new()
				free.fov = 62
				world.gameplay.shop.add_child(free)
				free.transform = Transform3D(Basis.IDENTITY, Vector3(q.x + f.x * far + f.y * 0.5, ShopLayout.F + 1.65, q.z + f.y * far - f.x * 0.5)).looking_at(Vector3(q.x, ShopLayout.F + 0.75, q.z))
				free.make_current()
	if s.has("pause"):
		world.pause_menu.visible = true
	get_viewport().disable_3d = false
	# Sky light is built up over several frames. Do that without drawing the world, which is slow here.
	var cam := get_viewport().get_camera_3d()
	var mask := cam.cull_mask
	cam.cull_mask = 0
	world.env._sun.shadow_enabled = false
	world.env._moon.shadow_enabled = false
	for i in 20:
		await RenderingServer.frame_post_draw
	cam.cull_mask = mask
	world.env._sun.shadow_enabled = true
	world.env._moon.shadow_enabled = true
	for i in int(s.get("frames", "2")):
		await RenderingServer.frame_post_draw
		print("  frame %d at %d ms, %d draw calls, %d primitives" % [i, Time.get_ticks_msec(), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, s.shot])
	get_viewport().disable_3d = true
	Input.action_release("move_forward")
	Input.action_release("sprint")
	if s.has("map"):
		world.toggle_map()
	if free:
		world.rig.camera.make_current()
		free.queue_free()
	if s.has("ui"):
		world.gameplay.ui.close()
	print("saved %s at %s height %.1f biome %s  t=%d ms" % [s.shot, p, y, Biomes.of(w.biome_at(p.x, p.y)).title, Time.get_ticks_msec()])


func _anywhere(kind: String) -> bool:
	for zi in 60:
		for xi in 60:
			for turn in 4:
				if world.gameplay.shop.furnishing.add(kind, Vector2(-7.5 + xi * 0.25, -7.5 + zi * 0.25), turn, 0) == "":
					return true
	return false


func _find(at: String, w: WorldData) -> Vector2:
	if at.begins_with("giant") and world.creatures.giants and not world.creatures.giants.list.is_empty():
		var g := world.creatures.giants.list[0]
		if at.ends_with(":auto"):   # The side with the clearest view.
			var best := Vector2(g.global_position.x, g.global_position.z)
			var least := INF
			for i in 32:
				var way := Vector2.from_angle(i * TAU / 32.0)
				var far := float(at.get_slice(":", 1))
				var here := Vector2(g.global_position.x, g.global_position.z)
				var stand := here + way * far
				var eye := w.height_at(stand.x, stand.y) + 2.5
				var bad := maxf(0.0, 1.0 - w.normal_at(stand.x, stand.y, 3.0).y) * 40.0 + absf(angle_difference(g.yaw, atan2(way.x, way.y)) - 0.6) * 2.0
				bad += maxf(0.0, absf(eye - 2.5 - g.global_position.y) - 3.0) * 4.0
				if w.water_level_at(stand.x, stand.y, eye - 2.5) > eye - 2.0:
					bad += 60.0
				for k in range(1, 9):
					var q := stand.lerp(here, k / 9.0)
					bad += maxf(0.0, w.height_at(q.x, q.y) - lerpf(eye, g.global_position.y + 4.0, k / 9.0)) * 12.0
					bad += world.gameplay.lumber.trees_near(q, 4.0).size() * (9.0 if k < 5 else 4.0)
				bad += world.gameplay.lumber.trees_near(stand, 9.0).size() * 9.0
				if bad < least:
					least = bad
					best = stand
			return best
		var o := g.forward().rotated(Vector3.UP, deg_to_rad(float(at.get_slice(":", 2)) if at.count(":") > 1 else 0.0)) * (float(at.get_slice(":", 1)) if at.contains(":") else 0.0)
		return Vector2(g.global_position.x + o.x, g.global_position.z + o.z)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	if at == "arrival" or at == "heart":
		var q := w.pois.filter(func(e: Dictionary) -> bool: return e.id == at)[0] as Dictionary
		return Vector2(q.x, q.z)
	if at.begins_with("wild:"):   # A scenery spot of an expedition, seen from ten metres.
		for e in world.places._wayside:
			if e.kind == at.trim_prefix("wild:"):
				return Vector2(e.x, e.z + 9.0)
		print("cannot find ", at)
	if at == "settlement":
		var q := HomeYard.spawn_point(w)
		return Vector2(q.x, q.z)
	if at.begins_with("shop:"):
		var l := at.trim_prefix("shop:").split_floats(",")
		var q := world.gameplay.shop.to_global(Vector3(l[0], 0, l[1]))
		return Vector2(q.x, q.z)
	if at.contains(","):
		return Vector2(float(at.get_slice(",", 0)), float(at.get_slice(",", 1)))
	if at == "bridge":
		var br := w.bridges[0]
		return Vector2(br.x, br.z) + Vector2(sin(br.rot), cos(br.rot)) * (br.length * 0.5 + 7.0) + Vector2(4, 3)
	if at.begins_with("road:"):
		var line := w.roads[int(at.trim_prefix("road:"))]
		return line[line.size() / 2]
	if at.begins_with("poi:"):
		for p in w.pois:
			if p.type == at.trim_prefix("poi:"):
				return Vector2(p.x, p.z)
	if at == "lake":
		var best := w.lakes[0]
		for l in w.lakes:
			if l.cells > best.cells and not l.frozen:
				best = l
		for i in 400:
			var q := Vector2(best.cx + i * 2.0, best.cz)
			if w.height_at(q.x, q.y) > best.level + 0.4:
				return q
	if at == "river":
		var best_line := w.rivers[0]
		var k := best_line.size() / 8 * 4
		return Vector2(best_line[k] + best_line[k + 3] + 5.0, best_line[k + 1])
	if at.begins_with("sea:"):   # sea:12 finds water about that deep
		var m := float(at.trim_prefix("sea:"))
		var l := SeaFloor.spots(w, "shot", 1, m * 0.85, m * 1.15, 10.0, 0.6)
		return Vector2(l[0].x, l[0].z)
	for i in 60000:
		var q := Vector2(rng.randf_range(-3600, 3600), rng.randf_range(-3600, 3500))
		var h := w.height_at(q.x, q.y)
		if at == "shore":
			if h > 0.8 and h < 1.6 and w.biome_at(q.x, q.y, h) == WorldData.Biome.COAST and w.height_at(q.x, q.y + 60.0) < -1.0:
				return q
		elif w.biome_weight(q.x, q.y, int(at.trim_prefix("biome:"))) > 0.97 and h > 0.8 and w.rim_at(q.x, q.y) < -100.0 and w.lake_at(q.x, q.y) < 0 and w.normal_at(q.x, q.y, 3.0).y > 0.9 and w.river_at(q.x, q.y).x > 30.0:
			return q
	return Vector2.ZERO


## Fills shelves, larders, pots and the queue so that there is something to see.
## Every workplace owned and staffed, beds planted, goods on the racks.
func _works_demo() -> void:
	var g := world.gameplay
	var prod := g.production
	g.book.reputation = 900.0
	g.book.money = 2340
	for p: Workplace in prod.works.values():
		p.owned = true
		p.set_level(2)
		var list := p.available()
		for i in mini(list.size(), 3):
			p.add_order(list[i].id, [-1, 5, 3][i])
		if p.id == "kitchen":
			continue
		for i in mini(list.size(), 4):
			p.output.add(ItemStack.make(list[i].id, 6, 0.3 + i * 0.15))
			for part in list[i].parts:
				if not String(part.any[0]).begins_with("#"):
					p.input.add(ItemStack.make(StringName(part.any[0]), part.n * 2, 0.5))
		p.input.add(ItemStack.make(&"firewood", 2, 0.5))
		for i in p.beds.size():
			if i < p.open_beds():
				p.beds[i].sow(list[i % list.size()].id, 0.5)
				p.beds[i].water = 1.0
				p.beds[i].t = [1.0, 0.7, 0.4, 0.9, 1.0][i % 5]
	for id: String in ["moonpetal", "venom_gland", "quartz", "emberroot", "honeycomb", "nettle", "spirit", "tallow", "nightbell"]:
		prod.works.alchemy.input.add(ItemStack.make(StringName(id), 3, 0.6))
	for t: String in WorksData.trades():
		var free: Array = prod.people.values().filter(func(w: Worker) -> bool: return not w.hired())
		free.sort_custom(func(a: Worker, b: Worker) -> bool: return a.skill(t) > b.skill(t))
		prod.hire(free[0], t)
		if free[0].place != "" and not prod.works[free[0].place].is_farm():
			free[0].act = {craft = String(prod.works[free[0].place].queue[0].id), t = 0.3, q = 0.5}
	var f := g.alchemy.flask
	f.pour_base(ItemStack.make(&"spirit", 1, 0.6))
	f.add(ItemStack.make(&"emberroot", 3, 0.6))
	f.fuel = 200.0
	f.fire = 0.8
	f.heat = 0.78
	f.t = 0.6
	g.alchemy.learn(&"healing_potion", true)
	g.alchemy.learn(&"ember_draught", true)


func _stock(customers: int) -> void:
	var g := world.gameplay
	var ids := "bread honey_cake berry_pie honeycomb apple yarrow candle blanket meat_stew frostmint rabbit_pelt iron_ore salve hatchet lantern_oil rope moonpetal bloodstone meat_pie herbal_tea".split(" ")
	var k := 0
	for f in g.shop.fixtures:
		for i in f.slots.size():
			if f.enabled and f.slots[i] == null and k % 9 != 8:
				f.put(i, ItemStack.make(StringName(ids[k % ids.size()]), 3 + k % 5, 0.3 + 0.1 * (k % 6)))
			k += 1
	if _filled:
		return
	_filled = true
	for id: String in "carrot cabbage turnip flour egg butter milk morel wild_onion thyme venison trout blackberry honeycomb salt firewood branch water".split(" "):
		(g.shop.pantry if id != "venison" else g.shop.cold).add(ItemStack.make(StringName(id), 5, 0.55))
	for id: String in "morel yarrow elderberry iron_ore wolf_pelt feather silver_ring bread moonpetal quartz antler".split(" "):
		g.pack.add(ItemStack.make(StringName(id), 4, 0.6))
	g.shop.kitchen.fire = 0.8
	for e: Array in [["pot", "carrot", 2], ["pot", "venison", 2], ["pot", "wild_onion", 1], ["pan", "trout", 1], ["bowl", "flour", 2], ["bowl", "egg", 1]]:
		g.shop.kitchen.vessels[e[0]].add(ItemStack.make(StringName(e[1]), e[2], 0.6))
	g.book.is_open = true
	for i in customers:
		g.shop.customers.send()


func _ui_arg(t: String) -> Variant:
	var a := t.get_slice(":", 1)
	var shop := world.gameplay.shop
	if t.begins_with("homecoming"):
		var haul: Array = []
		for id: String in ["log", "venison", "chanterelle", "resin", "honeycomb", "iron_ore", "silver_ring", "idol", "old_coin", "fox_pelt", "rat_tail", "spider_silk"]:
			haul.append(ItemStack.make(StringName(id), 3, 0.6).to_dict())
		return {place = "Harrow Woods", kind = "temperate", tier = 1, worth = 640, best = 410, hours = 6.0, seen = 7, left = 5, beaten = {wolf = 2, rat = 4}, opened = ["coast"], deeper = 2, haul = haul}
	if t.begins_with("shelf"):
		return shop.fixtures[int(a)]
	return shop.get(a) if t.begins_with("transfer") else a
