class_name Kitchen
extends Node3D
## The kitchen: hearth with pot, pan and bread oven, cutting board, mixing bowl, water barrel. It begins as a campfire
## with a pot and a board beside the hut, moves into a cookhouse when the player builds one, or into the back room of a
## larger shop. All positions are in kitchen space; the node itself is moved to the right place.
## Owns the vessels and their look. StationView handles the player's hands while cooking.

const HEARTH := Vector3(-4.59, 0.35, -3.5)
const TABLE := Vector3(-1.9, 1.255, -3.4)   ## Top of the preparation table.
const FUEL := {firewood = 0.4, branch = 0.14, coal = 0.55, driftwood = 0.25}

const FIRE := Vector3(-3.9, 0.35, -3.1)     ## The campfire beside the first table.
const CAMP := Vector2(-6.4, 2.6)            ## Where that table stands, in shop coordinates.

var shop: Shop
var stage := "camp"                         ## camp, shop or cookhouse
var game: Gameplay
var fire := 0.45
var vessels := {pot = KitchenVessel.new(&"pot"), pan = KitchenVessel.new(&"pan"), oven = KitchenVessel.new(&"oven"), bowl = KitchenVessel.new(&"bowl"), grill = KitchenVessel.new(&"grill"),
	stove_pot = KitchenVessel.new(&"pot"), stove_pan = KitchenVessel.new(&"pan")}
var stove: Node3D                           ## The iron stove, when one stands in the shop.
var stove_fuel := 0.3                       ## What is left to burn in it.
var stove_dial := 0.6                       ## Heat it is set to.
var stations: Dictionary[String, Node3D] = {}   ## Station name -> node whose origin is the working point.
var ladle: Node3D
var cleaver: Node3D
var bowl_spoon: Node3D
var oven_door: Node3D
var stir_angle := 0.0

var _fire_light := OmniLight3D.new()
var _flames: Array[MeshInstance3D] = []
var _steam := {}
var _food := {}
var _surface := {}
var _look_key := {}
var _spin := 0.0


func setup(s: Shop) -> void:
	shop = s
	game = s.game
	for k: String in ["pot", "pan", "oven", "grill", "stove_pot", "stove_pan"]:
		vessels[k].ready_to_serve.connect(_tell.bind(k, true))
		vessels[k].burned.connect(_tell.bind(k, false))


func at_shop() -> bool:
	return shop.layout.tier > 0 and game.property.find("cookhouse") == null


func has_station(k: String) -> bool:
	return stations.has(k)


## Sets up the kitchen where it belongs now. What is cooking goes on cooking.
func rebuild() -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	stations.clear()
	stove = null
	_food.clear()
	_steam.clear()
	_look_key.clear()
	_flames.clear()
	_fire_light = OmniLight3D.new()
	var house := game.property.find("cookhouse")
	stage = "cookhouse" if house else ("shop" if shop.layout.tier > 0 else "camp")
	match stage:
		"shop":
			transform = Transform3D.IDENTITY
		"cookhouse":
			global_transform = house.global_transform * Transform3D(Basis.IDENTITY, Vector3(2.54, -0.3, 3.5))
		"camp":
			position = Vector3(CAMP.x, 0, CAMP.y) - Vector3(TABLE.x, 0, TABLE.z)
			rotation = Vector3.ZERO
			var g := to_global(TABLE)
			position.y = game.world.data.height_at(g.x, g.z) - shop.global_position.y - 0.35
	if stage == "camp":
		_camp()
	else:
		_indoors()
		var body := StaticBody3D.new()   # Things to bump into.
		add_child(body)
		for q: Array in ShopLayout.BACK_KITCHEN.values():
			Shop._solid(body, Vector3(q[2], q[4], q[3]), Transform3D(Basis.IDENTITY, Vector3(q[0], 0.35 + q[4] * 0.5, q[1])))
	for k: String in ["pot", "pan", "oven", "bowl", "grill"]:
		_dress(k)


## Food and steam for one cooking place.
func _dress(k: String) -> void:
	if not stations.has(k):
		return
	var food := Node3D.new()
	stations[k].add_child(food)
	_food[k] = food
	if k != "bowl":
		_steam[k] = _make_steam(stations[k], {pot = 0.36, pan = 0.08, oven = 0.3, grill = 0.3}[k.trim_prefix("stove_")])


## The iron stove is a piece of furniture. It brings its own pot, pan and fire.
func attach_stove(root: Node3D) -> void:
	stove = root
	stations.stove_pot = _model("cauldron", Vector3(-0.27, 0.835, 0.04), 0.0, root)
	stations.stove_pot.scale = Vector3.ONE * 0.8
	stations.stove_pan = _model("pan", Vector3(0.27, 0.85, 0.04), -PI / 2 + 0.3, root)
	for k: String in ["stove_pot", "stove_pan"]:
		_dress(k)
		_look_key.erase(k)
		var x := -0.29 if k == "stove_pot" else 0.29
		var what := func() -> String:
			var text := "Cook in the pot" if k == "stove_pot" else "Cook in the pan"
			return text if vessels[k].contents.is_empty() else "%s   %s" % [text, vessels[k].state_text().to_lower()]
		Hotspot.make(root, Vector3(0.56, 1.0, 0.75), Vector3(x, 0.72, 0.03), what, func() -> void: game.ui.open_station(k), stations[k])


## How hot it is under a cooking place.
func heat_of(k: String) -> float:
	if k.begins_with("stove"):
		return stove_dial if stove and stove_fuel > 0.0 else 0.0
	return fire


func _barrel() -> void:
	_model("water_barrel", Vector3(-2.6, 0.35, -5.15), 0.0)
	Hotspot.make(self, Vector3(0.8, 1.2, 0.8), Vector3(-2.6, 0.95, -5.15), func() -> String: return "Scoop water", func() -> void:
		game.sound(&"splash", to_global(Vector3(-2.6, 1.2, -5.1)))
		scoop())


func scoop() -> void:
	var w := ItemStack.make(&"water", 1, 0.5)
	if shop.pantry.add(w) > 0:
		game.ui.notice("Water, to the pantry", &"water")
	elif game.pack.add(w) > 0:
		game.ui.notice("Water", &"water")


## Three poles over a fire and a board on two stumps.
func _camp() -> void:
	var g := to_global(FIRE)
	var h := Node3D.new()
	h.position = Vector3(FIRE.x, game.world.data.height_at(g.x, g.z) - global_position.y, FIRE.z)
	add_child(h)
	ModelSpawner.spawn(h, &"campfire", Transform3D(Basis.IDENTITY, Vector3.ZERO), 90.0)
	var pot_model := ModelSpawner.spawn(h, &"cauldron_tripod", Transform3D(Basis.IDENTITY, Vector3.ZERO), 90.0)
	var pot := Node3D.new()
	pot.position.y = 0.615
	pot.scale = Vector3.ONE * 1.5
	h.add_child(pot)
	ladle = _model("ladle", Vector3(0, 0.1, 0), 0.0, pot)
	stations.pot = pot
	stations.fire = h
	_model("camp_table", Vector3(TABLE.x, 0.355, TABLE.z), 0.0)
	Shop._solid(Shop._body_on(self), Vector3(1.7, 0.9, 0.7), Transform3D(Basis.IDENTITY, Vector3(TABLE.x, 0.8, TABLE.z)))
	_model("stool", Vector3(FIRE.x + 0.3, 0.35, FIRE.z - 1.35), 0.7)
	_board()
	_grill(h, Vector3(-0.82, 0.02, 0.2))
	_spot("pot", Vector3(0.9, 0.9, 0.9), h.position + Vector3(0, 0.85, 0), pot_model, "Cook in the pot")
	_build_fire(h, Vector3(0, 0.08, 0))


func _board() -> void:
	stations.board = _model("cutting_board", TABLE + Vector3(-0.55, 0, 0.12), 0.0)
	cleaver = _model("cleaver", TABLE + Vector3(-0.2, 0.012, 0.16), 0.0)
	cleaver.rotation = Vector3(PI / 2, 0.4, 0)
	_prep_spot()
	_spot("board", Vector3(0.75, 0.5, 0.95), TABLE + Vector3(-0.68, 0.12, 0.05), stations.board, "Chop on the cutting board")


## A grate over a bed of embers, drawn to the side of the fire.
func _grill(h: Node3D, at: Vector3) -> void:
	var g := _model("grill_grate", at, 0.0, h)
	stations.grill = Node3D.new()
	stations.grill.position = Vector3(0, 0.205, 0)
	g.add_child(stations.grill)
	_spot("grill", Vector3(0.6, 0.5, 0.55), transform.affine_inverse() * (transform * h.transform) * (at + Vector3(0, 0.25, 0.05)), g, "Grill over the embers")


func _prep_spot() -> void:
	Hotspot.make(self, Vector3(0.5, 0.5, 0.95), TABLE + Vector3(0, 0.12, 0.05), func() -> String: return "Lay out ingredients", func() -> void: game.ui.open_prep(), null)


func _indoors() -> void:
	_model("hearth", HEARTH, PI / 2)
	_model("prep_table", Vector3(-1.9, 0.35, -3.4), 0.0)
	_barrel()
	# Vessels sit in hearth coordinates: x along the wall, z into the room.
	var h := Node3D.new()
	h.position = HEARTH
	h.rotation.y = PI / 2
	add_child(h)
	var pot := _model("cauldron", Vector3(-0.34, 0.62, 0.06), 0.0, h)
	var pan := _model("pan", Vector3(-0.05, 0.45, 0.44), -PI / 2 + 0.25, h)
	oven_door = _model("oven_door", Vector3(0.41, 0.62, 0.56), 0.0, h)
	ladle = _model("ladle", Vector3(0, 0.1, 0), 0.0, pot)
	ladle.rotation.z = -0.25
	var oven := Node3D.new()
	oven.position = Vector3(0.7, 0.66, 0.2)
	h.add_child(oven)
	stations.pot = pot
	stations.pan = pan
	stations.oven = oven
	stations.fire = h
	stations.bowl = _model("mixing_bowl", TABLE + Vector3(0.55, 0, 0.08), 0.0)
	bowl_spoon = _model("ladle", Vector3(0.06, 0.03, 0), 0.0, stations.bowl)
	bowl_spoon.rotation.z = -0.5
	_board()
	_grill(h, Vector3(-0.92, 0.4, 0.36))
	_spot("pot", Vector3(0.6, 0.75, 0.55), h.transform * Vector3(-0.42, 0.85, 0.22), pot, "Cook in the pot")
	_spot("pan", Vector3(0.5, 0.35, 0.5), h.transform * Vector3(0.0, 0.5, 0.62), pan, "Cook in the pan")
	_spot("oven", Vector3(0.6, 0.7, 0.7), h.transform * Vector3(0.7, 0.92, 0.4), oven_door, "Use the bread oven")
	_spot("bowl", Vector3(0.75, 0.5, 0.95), TABLE + Vector3(0.68, 0.12, 0.05), stations.bowl, "Mix in the bowl")
	_build_fire(h, Vector3(-0.35, 0.42, 0))


func _model(name_id: String, p: Vector3, yaw: float, parent: Node3D = null) -> Node3D:
	return shop._model(name_id, p, yaw, parent if parent else self)


func _spot(kind: String, size: Vector3, at: Vector3, shown: Node3D, text: String) -> void:
	var what := func() -> String:
		if kind == "board" or vessels[kind].contents.is_empty():
			return text
		return "%s   %s" % [text, vessels[kind].state_text().to_lower()]
	Hotspot.make(self, size, at, what, func() -> void: game.ui.open_station(kind), shown)


func _build_fire(h: Node3D, at: Vector3) -> void:
	_fire_light.position = at + Vector3(0, 0.3, 0.5 if stage != "camp" else 0.0)
	_fire_light.light_color = Color(1.0, 0.60, 0.32)
	_fire_light.omni_range = 5.5
	_fire_light.shadow_enabled = false
	h.add_child(_fire_light)
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/hearth_flame.gdshader")
	mat.set_shader_parameter("noise_tex", load("res://assets/textures/noise_rgb.png"))
	for i in 7:
		var q := QuadMesh.new()
		q.size = Vector2(0.26, 0.42)
		q.center_offset = Vector3(0, 0.21, 0)
		var m := MeshInstance3D.new()
		m.mesh = q
		m.material_override = mat
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.position = at + Vector3([0.0, -0.2, 0.2, -0.1, 0.12, -0.28, 0.28][i], 0, [0.0, 0.06, 0.05, -0.12, -0.1, -0.04, -0.03][i])
		m.set_instance_shader_parameter("offset", i * 0.37)
		h.add_child(m)
		_flames.append(m)


func _make_steam(at: Node3D, y: float) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = 14
	p.lifetime = 2.2
	p.position.y = y
	p.emitting = false
	p.visibility_aabb = AABB(Vector3(-0.6, -0.2, -0.6), Vector3(1.2, 1.8, 1.2))
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	m.emission_sphere_radius = 0.11
	m.direction = Vector3.UP
	m.spread = 12.0
	m.initial_velocity_min = 0.22
	m.initial_velocity_max = 0.4
	m.gravity = Vector3(0, 0.05, 0)
	m.scale_min = 0.5
	m.scale_max = 1.2
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.25, 1.0])
	fade.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 0.13), Color(1, 1, 1, 0)])
	var ramp := GradientTexture1D.new()
	ramp.gradient = fade
	m.color_ramp = ramp
	p.process_material = m
	var q := QuadMesh.new()
	q.size = Vector2(0.26, 0.26)
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.vertex_color_use_as_albedo = true
	var g := GradientTexture2D.new()
	g.fill = GradientTexture2D.FILL_RADIAL
	g.fill_from = Vector2(0.5, 0.5)
	g.fill_to = Vector2(0.95, 0.5)
	var gg := Gradient.new()
	gg.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	g.gradient = gg
	mat.albedo_texture = g
	q.material = mat
	p.draw_pass_1 = q
	at.add_child(p)
	return p


func _tell(kind: String, done: bool) -> void:
	if game.world.player.global_position.distance_to(global_position) > 45.0:
		return
	var what: String = {grill = "grate", stove_pot = "pot on the stove", stove_pan = "pan on the stove"}.get(kind, kind)
	game.world.hud.toast("The %s smells ready." % what if done else "Something is burning in the %s." % what)
	game.sound(&"bell" if done else &"sizzle", to_global(HEARTH))


## All places the cook can reach for ingredients.
func larders() -> Array[Inventory]:
	return shop.larders() + ([game.pack] as Array[Inventory])


func add_fuel(id: StringName, to_stove := false) -> bool:
	if (stove_fuel if to_stove else fire) > 0.92:
		return false
	for inv: Inventory in [shop.storage, shop.pantry, game.pack]:
		if inv.remove_id(id, 1):
			if to_stove:
				stove_fuel = minf(stove_fuel + FUEL[String(id)], 1.0)
			else:
				fire = minf(fire + FUEL[String(id)], 1.0)
			game.sound(&"crate", stove.global_position if to_stove else to_global(HEARTH))
			return true
	return false


## Pushes the burning wood apart. The coals keep, but give less heat.
func damp() -> void:
	fire = maxf(fire - 0.22, 0.12)
	game.sound(&"scrape", to_global(HEARTH), -4.0)


func fuel_count(id: StringName) -> int:
	return shop.storage.count(id) + shop.pantry.count(id) + game.pack.count(id)


func advance(delta: float, dh: float, near: bool) -> void:
	var seconds := delta if dh < 0.5 else dh * 60.0
	var left := seconds
	while left > 0.0:   # Long skips in steps, because the fire dies down meanwhile.
		var step := minf(left, 5.0)
		for k: String in ["pot", "pan", "oven", "grill", "stove_pot", "stove_pan"]:
			vessels[k].advance(step, heat_of(k))
		fire = maxf(fire - step / 300.0, 0.0)
		if stove and (vessels.stove_pot.count() + vessels.stove_pan.count() > 0):   # Shut down it only smoulders.
			stove_fuel = maxf(stove_fuel - step / 900.0 * (0.4 + stove_dial), 0.0)
		left -= step
	if near:
		_update_look(delta)


func _update_look(delta: float) -> void:
	var f := Time.get_ticks_msec() * 0.001
	_fire_light.light_energy = (0.25 + fire * 2.6) * (0.9 + 0.1 * sin(f * 13.0) + 0.06 * sin(f * 29.0)) if fire > 0.01 else 0.0
	for i in _flames.size():
		_flames[i].visible = fire > i * 0.11 + 0.01
		_flames[i].scale = Vector3.ONE * (0.55 + fire * 0.75)
	_spin = lerpf(_spin, stir_angle, 1.0 - exp(-delta * 10.0))
	ladle.position = Vector3(cos(_spin) * 0.09, 0.09, sin(_spin) * 0.09)
	ladle.rotation = Vector3(sin(_spin) * 0.22, -_spin * 0.0, -cos(_spin) * 0.3)
	if stations.has("bowl"):
		_turn_spoon()
	for k: String in _food:
		_show_food(k, f)


func _turn_spoon() -> void:
	bowl_spoon.position = Vector3(cos(_spin) * 0.07, 0.03, sin(_spin) * 0.07)
	bowl_spoon.rotation = Vector3(sin(_spin) * 0.4, 0, -cos(_spin) * 0.45)


func _show_food(k: String, f: float) -> void:
	var v: KitchenVessel = vessels[k]
	if _steam.has(k):
		_steam[k].emitting = not v.contents.is_empty() and heat_of(k) > 0.05 and v.t > 0.12
	var key := [v.count(), v.contents.size(), int(v.t * 8.0), int(minf(v.stirs, 12.0)), v.turned_at >= 0.0]
	if key != _look_key.get(k):
		_look_key[k] = key
		_rebuild_food(k)
	if v.kind in [&"pot", &"bowl"] and _food[k].get_child_count() > 0:
		_food[k].rotation.y = -_spin * 0.35
		if v.kind == &"pot" and heat_of(k) > 0.05:
			for i in range(1, _food[k].get_child_count()):
				_food[k].get_child(i).position.y = 0.226 + 0.004 * sin(f * 5.0 + i * 1.7) * minf(v.t * 3.0, 1.0)


func _rebuild_food(place: String) -> void:
	var root: Node3D = _food[place]
	for c in root.get_children():
		root.remove_child(c)
		c.queue_free()
	var v: KitchenVessel = vessels[place]
	var k := String(v.kind)
	if v.contents.is_empty():
		return
	var burn := smoothstep(1.4, 2.2, v.t)
	if k == "pot" or k == "bowl":
		var mixed := smoothstep(1.0, 5.0, v.stirs) if k == "bowl" else 0.0
		var disc := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.205 if k == "pot" else 0.13
		cyl.bottom_radius = cyl.top_radius * 0.8
		cyl.height = 0.03
		cyl.radial_segments = 24
		disc.mesh = cyl
		disc.position.y = 0.21 if k == "pot" else 0.045 + 0.005 * v.count()
		var m := StandardMaterial3D.new()
		m.albedo_color = FoodLook.broth(v.contents, v.t) if k == "pot" else FoodLook.broth(v.contents, 0.0).lerp(Color(0.80, 0.72, 0.56), 0.6)
		m.metallic_specular = 0.25
		m.roughness = 0.35 if k == "pot" else 0.8
		disc.material_override = m
		root.add_child(disc)
		if k == "bowl" and mixed > 0.3:
			var ball := MeshInstance3D.new()
			var sp := SphereMesh.new()
			sp.radius = 0.1
			sp.height = 0.13
			ball.mesh = sp
			ball.material_override = m
			ball.position.y = 0.07
			ball.scale = Vector3.ONE * (0.6 + 0.4 * mixed)
			root.add_child(ball)
		var i := 0
		for s in v.contents:
			i += 1
			if s.def().food in [&"water", &"dairy", &"flour", &"spice"] and s.id != &"emberroot":
				continue
			var c := FoodLook.color(s.id).lerp(Color(0.32, 0.18, 0.09), clampf(v.t * 0.45, 0.0, 0.55)).lerp(Color(0.03, 0.025, 0.02), burn)
			if s.prep == &"chop" or s.def().food in [&"berry", &"grain", &"egg"]:
				var p := FoodLook.pieces(c, mini(s.count * 6, 26), Vector3(0.17, 0.0, 0.17) if k == "pot" else Vector3(0.1, 0.01, 0.1) * (1.2 - mixed * 0.4), i * 31, 1.25)
				p.position.y = 0.226 if k == "pot" else 0.075
				root.add_child(p)
			else:
				for q in mini(s.count, 3):
					var whole := Items.model(s.id)
					whole.scale = Vector3.ONE * minf(0.75, 0.16 / maxf(ShelfFixture.size_of(s.id).x, 0.05))
					var a := i * 1.9 + q * 2.1
					whole.position = Vector3(cos(a) * 0.09, 0.198 if k == "pot" else 0.06, sin(a) * 0.09)
					whole.rotation.y = a
					root.add_child(whole)
		return
	# Pan and oven show the food lying in place.
	var n := 0
	for s in v.contents:
		if s.def().food in [&"water", &"dairy"] and k in ["pan", "grill"] or s.id in [&"salt", &"pepper", &"butter"]:
			continue
		if s.prep == &"chop" or s.def().food in [&"berry", &"grain"]:
			var c := FoodLook.color(s.id).lerp(Color(0.30, 0.16, 0.07), clampf(v.t * 0.5, 0.0, 0.6)).lerp(Color(0.03, 0.025, 0.02), burn)
			var p := FoodLook.pieces(c, mini(s.count * 7, 28), Vector3(0.13, 0.012, 0.13), n * 13 + 3, 1.0)
			p.position.y = 0.018 if k in ["pan", "grill"] else 0.06
			root.add_child(p)
		else:
			for q in mini(s.count, 3):
				var whole := Items.model(s.id)
				var size := ShelfFixture.size_of(s.id)
				whole.scale = Vector3.ONE * minf(1.0, (0.26 if k in ["pan", "grill"] else 0.3) / maxf(size.x, size.z))
				whole.position = Vector3((n % 2 - 0.5) * 0.02, 0.016 + 0.01 * n, [0.0, 0.085, -0.085][n % 3])
				whole.rotation.y = 0.3 + n * 0.4 + (PI if v.turned_at >= 0.0 else 0.0)
				root.add_child(whole)
				_toast_surface(whole, v.t, burn)
				n += 1
		n += 1


## Browning for whole pieces.
static func _toast_surface(n: Node3D, t: float, burn: float) -> void:
	for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		for i in mi.get_surface_override_material_count():
			var m := mi.get_surface_override_material(i)
			if m is StandardMaterial3D:
				var c: StandardMaterial3D = m.duplicate()
				c.albedo_color = c.albedo_color.lerp(Color(0.36, 0.18, 0.07), clampf(t * 0.55, 0.0, 0.62)).lerp(Color(0.03, 0.025, 0.02), burn)
				mi.set_surface_override_material(i, c)


## Takes the food out. Returns the result of Recipes.finish.
func serve(kind: String) -> Dictionary:
	var v: KitchenVessel = vessels[kind]
	var res := Recipes.finish(v.kind, v.contents, v.t if kind != "bowl" else 1.0, v.care(), v.heat())
	if kind == "bowl" and v.stirs < 1.5 and not v.contents.is_empty():
		return {stack = null, recipe = null, notes = PackedStringArray(["Stir it first."]), kept = true}
	if res.stack == null:
		if kind == "bowl":
			res.kept = true
			return res
		v.empty()
		return res
	if v.kind == &"pot" and res.recipe and game.book.has(&"big_pot"):
		res.stack.count += 1
	res.made = res.stack.count
	v.empty()
	var s: ItemStack = res.stack
	if res.recipe:
		var fresh_find := not game.known.has(res.recipe.id)
		game.note_cooked(res.recipe.id, s.count, s.quality)
		if fresh_find:
			game.learn(res.recipe.id)
	var out := s.copy()
	if kind == "bowl":
		shop.pantry.add(s)
	if s.count > 0:
		game.pack.add(s)
	if s.count > 0:
		shop.pantry.add(s)
	if s.count > 0:
		game.drop_stack(s, game.world.player.global_position)
	res.stack = out
	return res


func to_dict() -> Dictionary:
	var d := {fire = fire, stove_fuel = stove_fuel, stove_dial = stove_dial}
	for k: String in vessels:
		d[k] = vessels[k].to_dict()
	return d


func from_dict(d: Dictionary) -> void:
	fire = d.get("fire", fire)
	stove_fuel = d.get("stove_fuel", stove_fuel)
	stove_dial = d.get("stove_dial", stove_dial)
	for k: String in vessels:
		vessels[k].from_dict(d.get(k, {}))
