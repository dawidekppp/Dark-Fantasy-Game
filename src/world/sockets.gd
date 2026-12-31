class_name Sockets
extends RefCounted
## Models carry empties called "S-<what>-<n>". This turns them into furniture, working doors, lights, fires, smoke and room volumes.

const BUILDINGS: Array[StringName] = [&"cottage_a", &"cottage_b", &"cottage_c", &"stone_house", &"townhouse_a", &"townhouse_b", &"ell_house", &"tavern", &"smithy", &"warehouse", &"workshop", &"apothecary", &"barn", &"granary", &"shed", &"chapel", &"gatehouse", &"shop", &"sawmill", &"tannery", &"greenhouse"]
## Light that belongs to a prop: position (Godot axes), range, energy, night = only burns after dark.
const LIGHTS := {
	candle_lit = {pos = Vector3(0, 0.28, 0), reach = 4.6, energy = 0.55}, candelabra = {pos = Vector3(0, 1.7, 0), reach = 5.5, energy = 0.8}, chandelier = {pos = Vector3(0, -0.45, 0), reach = 9.0, energy = 1.25},
	lantern_hang = {pos = Vector3(0, -0.3, 0), reach = 9.0, energy = 1.2}, lantern_wall = {pos = Vector3(0, 0.0, 0.34), reach = 11.0, energy = 3.2, night = true}, lamp_post = {pos = Vector3(0.55, 2.2, 0), reach = 14.0, energy = 5.0, night = true},
}


static func unpack(node: Node3D, builder: PlaceBuilder, lived_in: bool) -> void:
	_light_of(node, node.name.rstrip("0123456789"), lived_in)
	for s: Node3D in node.find_children("S-*", "Node3D", true, false):
		var what := String(s.name).get_slice("-", 1)
		match what:
			"room":
				_room(node, s, lived_in)
			"smoke":
				if lived_in:
					_smoke(s)
			"fire", "fire_forge":
				if lived_in:
					_fire(s, what == "fire_forge")
			"light_ice":
				_lamp(s, Vector3.ZERO, Color(0.35, 0.7, 1.0), 9.0, 1.1, false, false)
			"light_moss":
				_lamp(s, Vector3.ZERO, Color(0.45, 0.95, 0.35), 8.0, 1.3, false, true)
			"light_beacon":
				_lamp(s, Vector3.ZERO, Color(1.0, 0.66, 0.34), 30.0, 6.0, true, true)
				s.add_child(Effects.flame(Vector2(0.9, 1.0)))
			"light_rune":
				_lamp(s, Vector3.ZERO, Color(0.3, 0.95, 0.85), 11.0, 1.4, false, false)
			_:
				if what.begins_with("door"):
					builder.next(func() -> void: Door.hang(s, StringName(what)))
				elif lived_in or what != "candle_lit":
					builder.next(_furnish.bind(s, StringName(what), builder, lived_in))


static func _furnish(s: Node3D, id: StringName, builder: PlaceBuilder, lived_in: bool) -> void:
	if not is_instance_valid(s):
		return
	var inside := not Rooms.at(s.global_position + Vector3(0, 0.3, 0)).is_empty()
	var item := ModelSpawner.spawn(s, id, Transform3D.IDENTITY, 42.0 if inside else 120.0, lived_in, inside)
	unpack(item, builder, lived_in)


static func _light_of(node: Node3D, id: String, lived_in: bool) -> void:
	if lived_in and LIGHTS.has(id):
		var l: Dictionary = LIGHTS[id]
		_lamp(node, l.pos, Color(1.0, 0.74, 0.46), l.reach, l.energy, l.get("night", false), true)


static func _lamp(parent: Node3D, pos: Vector3, color: Color, reach: float, energy: float, night: bool, flicker: bool) -> FlameLight:
	var l := FlameLight.new()
	l.position = pos
	l.light_color = color
	l.omni_range = reach
	l.omni_attenuation = 1.25
	l.light_energy = 0.0 if night else energy
	l.base = energy
	l.flicker = 0.10 if flicker else 0.0
	l.light_specular = 0.35
	l.distance_fade_enabled = true
	l.distance_fade_begin = 130.0 if night else 34.0 + reach * 2.0
	l.distance_fade_length = 20.0
	if night:
		l.add_to_group("night_lights")
		l.set_meta("energy", energy)
	parent.add_child(l)
	return l


static func _fire(s: Node3D, forge: bool) -> void:
	var l := _lamp(s, Vector3(0, 0.55, 0.35 if not forge else 0.0), Color(1.0, 0.46, 0.17), 8.5, 2.2, false, true)
	l.flicker = 0.28
	l.shadow_enabled = true
	l.distance_fade_shadow = 14.0
	l.omni_shadow_mode = OmniLight3D.SHADOW_DUAL_PARABOLOID
	s.add_child(Effects.flame(Vector2(0.75, 0.85) if not forge else Vector2(0.5, 0.45)))
	s.add_child(Effects.sparks())
	var a := AudioStreamPlayer3D.new()
	a.stream = Effects.loop("fire_loop")
	a.bus = "Ambience"
	a.unit_size = 2.6
	a.max_distance = 22.0
	a.autoplay = true
	s.add_child(a)


static func _smoke(s: Node3D) -> void:
	s.add_child(Effects.chimney_smoke())


static func _room(node: Node3D, s: Node3D, lived_in: bool) -> void:
	var v := RoomVolume.new()
	v.size = s.scale.abs() if s.scale != Vector3.ONE else Vector3.ONE
	v.kind = &"cave" if String(node.name).begins_with("cave") or String(node.name).begins_with("mine") or String(node.name).begins_with("barrow") else (&"home" if lived_in else &"ruin")
	v.transform = Transform3D(Basis.from_euler(s.rotation), s.position)
	s.get_parent().add_child(v)
