class_name LabBench
extends Node3D
## The alchemist's gear on the ground floor of the tower: mortar and pestle on the table, the flask over the furnace,
## bellows beside it. Shows the state of the flask; AlchemyView moves the hands. Coordinates are those of the building.

const MORTAR := Vector3(-3.5, 1.115, -0.2)
const FURNACE := Vector3(-2.3, 0.34, 0.5)
const FLASK := Vector3(-2.3, 1.185, 0.5)

var game: Gameplay
var pestle: Node3D
var flask: Node3D
var stirrer: Node3D
var bellows: Node3D
var grind_angle := 0.0
var press := 0.0                   ## Bellows, 0..1.
var _liquid := MeshInstance3D.new()
var _surface := StandardMaterial3D.new()
var _glow := OmniLight3D.new()
var _flame: Node3D
var _steam: GPUParticles3D
var _powder := Node3D.new()
var _powder_key := ""


static func model(id: StringName) -> Node3D:
	var n: Node3D = (load(ModelSpawner.path_of(id)) as PackedScene).instantiate()
	MaterialLibrary.apply(n)
	return n


func setup(g: Gameplay) -> void:
	game = g
	_put(&"mortar", MORTAR)
	pestle = _put(&"pestle", MORTAR + Vector3(0.03, 0.05, 0))
	flask = _put(&"flask", FLASK)
	stirrer = _put(&"stirrer", FLASK + Vector3(0, 0.02, 0))
	bellows = _put(&"hand_bellows", FURNACE + Vector3(0.62, 0.22, 0), -PI * 0.5)
	add_child(_powder)
	_powder.position = MORTAR + Vector3(0, 0.05, 0)
	var ball := SphereMesh.new()   # Filled to two thirds: a slightly flattened ball inside the glass.
	ball.radius = 0.122
	ball.height = 0.18
	ball.radial_segments = 24
	ball.rings = 12
	_liquid.mesh = ball
	_liquid.position = FLASK + Vector3(0, 0.1, 0)
	_liquid.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_surface.roughness = 0.12
	_surface.metallic_specular = 0.6
	_liquid.material_override = _surface
	add_child(_liquid)
	_glow.light_color = Color(1.0, 0.5, 0.2)
	_glow.position = FURNACE + Vector3(0.42, 0.25, 0)
	_glow.omni_range = 3.2
	_glow.distance_fade_enabled = true
	add_child(_glow)
	_flame = Effects.flame(Vector2(0.22, 0.2))
	_flame.position = FURNACE + Vector3(0.12, 0.16, 0)
	add_child(_flame)
	_steam = game.shop.kitchen._make_steam(self, 0.0)
	_steam.position = FLASK + Vector3(0, 0.42, 0)
	Hotspot.make(self, Vector3(1.0, 1.4, 1.0), FURNACE + Vector3(0, 0.7, 0), _prompt, func() -> void: game.ui.open_lab(), flask)
	Hotspot.make(self, Vector3(0.7, 0.6, 0.8), MORTAR + Vector3(0, 0.2, 0), _prompt, func() -> void: game.ui.open_lab(), pestle)


func _put(id: StringName, at: Vector3, yaw := 0.0) -> Node3D:
	var n := model(id)
	n.position = at
	n.rotation.y = yaw
	add_child(n)
	return n


func _prompt() -> String:
	if not game.production.works.alchemy.owned:
		return ""
	var f := game.alchemy.flask
	return "Work with mortar and flask" + ("" if f.is_empty() else "   %s" % f.state_text().to_lower())


## Colour of a mixture. Every pull has its own tint, so an experienced eye reads the flask.
static func tint(f: Flask) -> Color:
	var c: Color = {&"water": Color(0.62, 0.72, 0.70), &"spirit": Color(0.80, 0.76, 0.60), &"tallow": Color(0.86, 0.80, 0.62)}.get(f.base, Color(0.5, 0.48, 0.42))
	var e := f.essence
	var n := maxf(e.length(), 0.01)
	var target := Color(0, 0, 0)
	var sum := 0.0
	for a: Array in [[e.x, Color(0.24, 0.50, 0.14), Color(0.42, 0.44, 0.02)], [e.y, Color(0.86, 0.26, 0.05), Color(0.30, 0.66, 0.90)], [e.z, Color(0.52, 0.46, 0.40), Color(0.34, 0.16, 0.56)]]:
		var w := absf(a[0]) / n
		target += (a[1] if a[0] > 0.0 else a[2]) * w * w
		sum += w * w
	if sum > 0.0:
		c = c.lerp(target / sum, clampf(n / 6.0, 0.0, 0.9))
	return c.lerp(Color(0.05, 0.04, 0.03), clampf((f.t - 1.7) * 0.8, 0.0, 0.85))


## Shows what is in the mortar.
func show_mortar(s: ItemStack, worked: float) -> void:
	var key := "" if s == null else "%s%d%d" % [s.id, s.count, int(worked * 5.0)]
	if key == _powder_key:
		return
	_powder_key = key
	GamePanel.clear(_powder)
	if s == null:
		return
	if worked < 0.55:
		var box := ShelfFixture.size_of(s.id)
		for i in mini(s.count, 4):
			var m := Items.model(s.id)
			m.scale = Vector3.ONE * minf(1.0, 0.09 / maxf(maxf(box.x, box.z), 0.01)) * (1.0 - worked * 0.7)
			m.position = Vector3(cos(i * 1.9) * 0.028, 0.004 + i * 0.012, sin(i * 1.9) * 0.028)
			m.rotation.y = i * 2.1
			_powder.add_child(m)
	if worked > 0.2:
		var heap := FoodLook.pieces(FoodLook.color(s.id), int(26 * worked) + 6, Vector3(0.05, 0.004, 0.05), 3, 0.35)
		_powder.add_child(heap)


func _process(delta: float) -> void:
	if game == null or not visible:
		return
	var f := game.alchemy.flask
	var now := Time.get_ticks_msec() * 0.001
	_glow.light_energy = f.fire * 2.6 * (0.9 + 0.1 * sin(now * 11.0)) if f.fuel > 0.0 or f.fire > 0.05 else 0.0
	_flame.visible = f.fire > 0.06
	_flame.scale = Vector3.ONE * (0.4 + f.fire * 0.9)
	_liquid.visible = f.base != &"" or not f.solids.is_empty()
	var c := tint(f)
	_surface.albedo_color = c
	var clear := f.potion() != null and f.t >= 1.0 and f.t < 1.6
	_surface.emission_enabled = clear
	_surface.emission = c
	_surface.emission_energy_multiplier = 0.35
	var boil := smoothstep(0.35, 0.9, f.heat) if _liquid.visible else 0.0
	_liquid.position.y = FLASK.y + 0.1 + sin(now * 21.0) * 0.002 * boil
	_steam.emitting = boil > 0.15
	press = move_toward(press, 0.0, delta * 2.0)
	bellows.scale = Vector3(1, 1.0 - press * 0.45, 1)
	pestle.position = MORTAR + Vector3(cos(grind_angle) * 0.045, 0.05, sin(grind_angle) * 0.045)
	pestle.rotation = Vector3(sin(grind_angle) * 0.35, 0, -cos(grind_angle) * 0.35)
	stirrer.rotation = Vector3(0.05, now * 0.4 * boil, 0.09)
