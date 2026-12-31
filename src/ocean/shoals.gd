class_name Shoals
extends Node3D
## Schools of small fish and drifting jellyfish. One MultiMesh per school, moved by formula: fish circle their school's
## middle, the middle wanders, and all of them dart away from the player and from hunters. They can be speared.

## model: [shallowest floor, deepest floor, fish, spread, speed, item, weight, swims at (share of the depth, 0 = floor)]
const KINDS := {
	sprat = [3.0, 40.0, 64, 3.4, 1.5, &"sprat", 1.0, 0.55], redfin = [4.0, 34.0, 18, 2.8, 0.8, &"redfin", 1.0, 0.18], cod = [8.0, 50.0, 12, 4.0, 0.7, &"cod", 0.8, 0.14],
	lanternfish = [28.0, 110.0, 34, 5.0, 0.9, &"lanternfish", 1.6, 0.2], jelly = [5.0, 110.0, 9, 8.0, 0.12, &"", 0.5, 0.6],
}
const LIMIT := 8
const FAR := 72.0

class School:
	var kind := ""
	var node: MultiMeshInstance3D
	var mid := Vector3.ZERO
	var vel := Vector3.ZERO
	var seeds := PackedFloat32Array()    ## Four numbers per fish: phase, ring, height, pace.
	var t := randf() * 100.0
	var fear := 0.0
	var from := Vector3.ZERO
	var turn := randf() * TAU
	var skip := 0.0

var game: Gameplay
var data: WorldData
var hush := false                   ## Something huge is near: every fish has gone.
var schools: Array[School] = []
var _buffer := PackedFloat32Array()
var _timer := 0.0
var _sting := 0.0


func setup(g: Gameplay) -> void:
	game = g
	data = g.world.data
	g.world.creatures.thrust.connect(_on_thrust)


func clear() -> void:
	for s in schools:
		s.node.queue_free()
	schools.clear()


func add(kind: String, at: Vector3) -> School:
	var d: Array = KINDS[kind]
	var s := School.new()
	s.kind = kind
	s.mid = at
	s.vel = Vector3.FORWARD.rotated(Vector3.UP, s.turn) * float(d[4])
	for i in int(d[2]):
		s.seeds.append_array([randf(), sqrt(randf()), randf_range(-1.0, 1.0), randf()])
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = SeaGarden.mesh_of(StringName(kind))
	mm.instance_count = int(d[2])
	s.node = MultiMeshInstance3D.new()
	s.node.multimesh = mm
	s.node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	s.node.custom_aabb = AABB(Vector3.ONE * -14.0, Vector3.ONE * 28.0)
	add_child(s.node)
	schools.append(s)
	_draw(s)
	return s


func _choose(depth: float) -> String:
	var total := 0.0
	for k: String in KINDS:
		if depth > KINDS[k][0] and depth < KINDS[k][1]:
			total += KINDS[k][6]
	var r := randf() * total
	for k: String in KINDS:
		if depth > KINDS[k][0] and depth < KINDS[k][1]:
			r -= KINDS[k][6]
			if r <= 0.0:
				return k
	return ""


func advance(delta: float, eye: Vector3) -> void:
	_timer -= delta
	if _timer <= 0.0:
		_timer = 0.5
		for s: School in schools.duplicate():
			if s.mid.distance_to(eye) > FAR + 14.0 or s.seeds.is_empty():
				s.node.queue_free()
				schools.erase(s)
		if schools.size() < LIMIT and not hush:
			var a := randf() * TAU
			var r := randf_range(26.0, 58.0)
			var x := eye.x + cos(a) * r
			var z := eye.z + sin(a) * r
			var depth := SeaFloor.depth_at(data, x, z)
			var kind := _choose(depth)
			if kind != "":
				add(kind, Vector3(x, -depth + clampf(depth * float(KINDS[kind][7]) * randf_range(0.6, 1.3), 1.4, maxf(depth - 1.5, 1.4)), z))
	_sting -= delta
	for s in schools:
		_move(s, delta, eye)


func _move(s: School, delta: float, eye: Vector3) -> void:
	var d: Array = KINDS[s.kind]
	s.t += delta
	var gap := s.mid.distance_to(eye)
	s.skip -= delta
	if s.skip > 0.0:
		return
	var dt := delta + maxf(-s.skip, 0.0)
	s.skip = 0.0 if gap < 24.0 else (0.05 if gap < 45.0 else 0.12)   # Fish far away move in larger steps.
	dt = maxf(dt, s.skip)
	s.turn += sin(s.t * 0.37 + s.seeds[0] * 9.0) * dt * 0.5
	var want := Vector3(sin(s.turn), 0, cos(s.turn)) * float(d[4])
	var p := game.world.player
	if s.kind != "jelly":
		var near := p.global_position + Vector3(0, 1, 0)
		var scare := 5.5 if p.velocity.length() > 2.6 else 3.2
		for c in game.world.creatures.creatures:
			if c is SeaCreature and c.def.damage > 0.0 and c.global_position.distance_to(s.mid) < 7.0 + c.def.radius * 3.0:
				near = c.global_position
				scare = 7.0 + c.def.radius * 3.0
				break
		if near.distance_to(s.mid) < scare + float(d[3]) * 0.4 or hush:
			s.fear = 1.0
			s.from = near
		if s.fear > 0.0:
			want += (s.mid - s.from).normalized() * 6.5 * s.fear
			s.fear = maxf(s.fear - dt * 0.35, 0.0)
	else:
		want.y = 0.12 * sin(s.t * 0.21)
		if _sting <= 0.0 and p.mode == Player.Mode.SWIM and gap < float(d[3]) + 2.0:
			for i in s.seeds.size() / 4:
				if at(s, i).distance_to(p.global_position + Vector3(0, 1.0, 0)) < 0.95:
					_sting = 3.0
					p.hurt(7.0, "Stung by a jellyfish")
					game.world.hud.toast("Threads like hot wire. Keep clear of the jellyfish.")
					break
	var floor_y := data.height_at(s.mid.x, s.mid.z)
	var low := floor_y + 1.2 + float(d[3]) * 0.22
	want.y += (clampf(low - s.mid.y, 0.0, 3.0) - clampf(s.mid.y + 1.2 + float(d[3]) * 0.25, 0.0, 3.0)) * 1.2
	s.vel = s.vel.lerp(want, 1.0 - exp(-dt * (4.0 if s.fear > 0.3 else 1.2)))
	s.mid += s.vel * dt
	if floor_y > -2.0:   # Beached: turn round.
		s.turn += PI
		s.mid -= s.vel * dt * 4.0
	_draw(s)


## Where fish number i is now.
func at(s: School, i: int) -> Vector3:
	return s.mid + _offset(s, i, s.t)


func _offset(s: School, i: int, t: float) -> Vector3:
	var d: Array = KINDS[s.kind]
	var o := i * 4
	var ph := s.seeds[o] * TAU
	var ring := s.seeds[o + 1]
	var spread := float(d[3]) * (1.0 + s.fear * 0.7)
	var w := t * (0.35 + 0.35 * s.seeds[o + 3]) * float(d[4]) / maxf(float(d[3]) * 0.45, 0.5) + ph
	return Vector3(cos(w) * spread * ring * 1.35, s.seeds[o + 2] * spread * 0.32 + sin(t * 0.9 + ph * 3.0) * 0.22, sin(w) * spread * ring)


func _draw(s: School) -> void:
	var n := s.seeds.size() / 4
	_buffer.resize(n * 16)
	var jelly := s.kind == "jelly"
	s.node.position = s.mid
	for i in n:
		var a := _offset(s, i, s.t)
		var f := (_offset(s, i, s.t + 0.12) - a) / 0.12 + s.vel
		var z := f.normalized() if f.length_squared() > 0.0001 else Vector3.FORWARD
		var size := 0.75 + 0.5 * s.seeds[i * 4 + 3]
		if jelly:
			z = Vector3(cos(s.seeds[i * 4] * TAU), 0, sin(s.seeds[i * 4] * TAU))
		var x := Vector3.UP.cross(z).normalized() * size
		var y := z.cross(x)
		z *= size
		var o := i * 16
		_buffer[o] = x.x; _buffer[o + 1] = y.x; _buffer[o + 2] = z.x; _buffer[o + 3] = a.x
		_buffer[o + 4] = x.y; _buffer[o + 5] = y.y; _buffer[o + 6] = z.y; _buffer[o + 7] = a.y
		_buffer[o + 8] = x.z; _buffer[o + 9] = y.z; _buffer[o + 10] = z.z; _buffer[o + 11] = a.z
		_buffer[o + 12] = s.seeds[i * 4]; _buffer[o + 13] = clampf(f.length() / 6.0, 0.0, 1.0); _buffer[o + 14] = 0.0; _buffer[o + 15] = 0.0
	s.node.multimesh.buffer = _buffer


func _on_thrust(from: Vector3, dir: Vector3, reach: float, hits: Array[Creature]) -> void:
	if not hits.is_empty():
		return
	for s in schools:
		if s.mid.distance_to(from) > 13.0 or KINDS[s.kind][5] == &"":
			continue
		for i in s.seeds.size() / 4:
			var to := at(s, i) - from
			if to.length() < reach and to.normalized().dot(dir) > 0.72:
				var spot := from + to
				for k in 4:
					s.seeds.remove_at(i * 4)
				s.node.multimesh.instance_count = s.seeds.size() / 4
				s.fear = 1.0
				s.from = from
				_draw(s)
				var got := ItemStack.make(KINDS[s.kind][5], 1, clampf(randfn(0.7, 0.15), 0.1, 1.0))   # Fresh off the blade.
				game.collect(got)
				if got.count > 0:
					game.drop_stack(got, spot)
				game.count("speared")
				game.sound(&"splash", spot, -14.0)
				return
