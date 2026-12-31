class_name SeaCreature
extends Creature
## An animal that lives in open water. It steers in three dimensions between the sea floor and the surface.
## The brain sets `aim` (wanted direction) and `pace` (wanted speed in m/s) instead of gait and heading.

var aim := Vector3.FORWARD
var pace := 0.0
var pitch := 0.0
var roll := 0.0
var length := 2.0                  ## Nose to tail in metres, from the habitat table.
var back := 0.4                    ## Height of the back above the middle: how far under the surface it stays.
var agile := 1.0                   ## Factor on turning, lowered while a heavy animal charges.
var breach := false                ## Allowed to break the surface.
var frozen := false                ## Something else moves the body (tests).
var velocity3 := Vector3.ZERO
var _shape: CollisionShape3D
var _bob := randf() * 9.0


func setup(species: SpeciesDef, model: StringName, world: WorldData, ecosystem: Ecosystem, group: Herd, scale_factor: float) -> void:
	super(species, model, world, ecosystem, group, scale_factor)
	collision_mask = 0
	var h: Dictionary = SeaLife.habitat(species.id)
	length = float(h.get("length", 2.0)) * size
	back = float(h.get("back", 0.4)) * size
	_shape = get_child(0)
	var c := _shape.shape as CapsuleShape3D
	c.radius = def.radius * size
	c.height = maxf(length * 0.9, c.radius * 2.0)
	_shape.position = Vector3.ZERO
	if _voice:
		_voice.position = Vector3.ZERO
		_voice.unit_size = 12.0 + length * 3.5
		_voice.max_distance = 120.0 + length * 45.0
	brain = _make_brain()


func _make_brain() -> CreatureBrain:
	return SeaBrain.new(self)


func place(p: Vector3, facing: float) -> void:
	super(p, facing)
	aim = forward()
	_pose()


func forward3() -> Vector3:
	return Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch))


func mouth() -> Vector3:
	return global_position + forward3() * length * 0.42


func nearest_point(p: Vector3) -> Vector3:
	var f := forward3()
	return global_position + f * clampf((p - global_position).dot(f), -length * 0.4, length * 0.42)


func girth() -> float:
	return def.radius * size


## A sword swung from the shore or the shallows finds the nearest part of the body too.
func hit_point(from: Vector3) -> Vector3:
	return nearest_point(from)


func hit_radius() -> float:
	return girth()


func natural_speed(clip: String) -> float:
	return _speeds.get(clip, 0.0) * size * def.model_scale


func cruise() -> float:
	return natural_speed("swim") * def.walk_factor


func sprint() -> float:
	return natural_speed("dash") * def.run_factor


func _physics_process(delta: float) -> void:
	delta = lod.step(delta, global_position.distance_to(eco.focus))
	lod.animate(_anim, _seen or dead or _once != "")
	if delta <= 0.0:
		return
	_near = lod.level == CreatureLod.Level.NEAR
	if dead:
		_rest(delta)
		return
	var dt := lod.thought()
	if dt > 0.0:
		brain.think(dt)
	if lod.level == CreatureLod.Level.ASLEEP:
		return
	_cooldown -= delta
	if _strike_at >= 0.0:
		_strike_at -= delta
		if _strike_at < 0.0:
			_land_strike()
	if not frozen:
		_move(delta)
	_animate(delta)


func _move(delta: float) -> void:
	var dir := aim.normalized() if aim.length_squared() > 0.0001 else forward3()
	var rate := def.turn_rate * agile * delta
	var off := angle_difference(yaw, atan2(dir.x, dir.z)) if Vector2(dir.x, dir.z).length() > 0.05 else 0.0
	var turned := clampf(off, -rate, rate)
	yaw = wrapf(yaw + turned, -PI, PI)
	pitch += clampf(clampf(asin(clampf(dir.y, -1.0, 1.0)), -0.95, 0.95) - pitch, -rate * 0.8, rate * 0.8)
	roll = lerpf(roll, clampf(-turned / maxf(delta, 0.001) * 0.45, -0.6, 0.6), 1.0 - exp(-delta * 3.0))
	speed = move_toward(speed, pace * (0.6 if absf(off) > 1.3 else 1.0), delta * maxf(pace, 2.0) * (1.6 if length < 6.0 else 0.75))
	var p := global_position + forward3() * speed * delta
	var floor_y := data.height_at(p.x, p.z) + def.radius * size * 1.1 + 0.15
	var top := -back * (0.55 if breach else 1.15)
	if floor_y > top - 0.1:   # Too shallow: slide back towards deeper water.
		var out := data.sea_dir
		p = global_position + Vector3(out.x, 0, out.y) * delta * 2.0
		aim = Vector3(out.x, -0.1, out.y)
		floor_y = minf(data.height_at(p.x, p.z) + def.radius * size, top)
	if p.y < floor_y:
		p.y = lerpf(p.y, floor_y, clampf(delta * 6.0, 0.0, 1.0)) if floor_y - p.y < 3.0 else floor_y
		pitch = maxf(pitch, pitch * 0.9)
	elif p.y > top:
		p.y = lerpf(p.y, top, clampf(delta * 5.0, 0.0, 1.0))
	velocity3 = (p - global_position) / maxf(delta, 0.001)
	global_position = p
	depth = -p.y
	_pose()


func _pose() -> void:
	var b := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, -pitch) * Basis(Vector3.BACK, roll)
	_model.basis = b.scaled_local(Vector3.ONE * size * def.model_scale)
	if _shape:
		_shape.basis = b * Basis(Vector3.RIGHT, PI * 0.5)


func _animate(delta: float) -> void:
	_flash = maxf(_flash - delta * 4.0, 0.0)
	if _flash > 0.0 or _meshes[0].has_meta("lit"):
		for mi in _meshes:
			mi.set_instance_shader_parameter("flash", _flash)
		if _flash > 0.0:
			_meshes[0].set_meta("lit", true)
		else:
			_meshes[0].remove_meta("lit")
	if _voice:
		_voice_wait -= delta
		if _voice_wait < 0.0:
			_voice_wait = randf_range(18.0, 50.0)
			say("call", -4.0)
	if _once != "":
		return
	if speed > 0.25 or not has_clip("idle"):
		var clip := "dash" if speed > lerpf(natural_speed("swim"), natural_speed("dash"), 0.35) else "swim"
		_play(clip)
		_anim.speed_scale = clampf(speed / maxf(natural_speed(clip), 0.05), 0.4, 1.7)
	else:
		_anim.speed_scale = 1.0
		_play(stance if has_clip(stance) else "idle")


func _land_strike() -> void:
	if not is_instance_valid(_strike_target):
		return
	var victim := _strike_target
	var boat: Boat = (victim as Player).seat as Boat if victim is Player else null
	var at := boat.global_position if boat else (victim.global_position + Vector3(0, 1.0, 0) if victim is Player else victim.global_position)
	var to := at - mouth()
	if to.length() > def.reach * size + (1.7 if boat else 0.7) + (victim.girth() if victim is Creature else 0.0) or to.normalized().dot(forward3()) < -0.2 and to.length() > 1.5:
		return
	if boat:
		boat.damage(def.damage * size, global_position)
	elif victim is Creature:
		(victim as Creature).take_hit(def.damage * size, self)
	elif victim is Player:
		var hit := (victim as Player).take_hit(def.damage * size, global_position, ("%s took you" if def.title.begins_with("The ") else "Killed by a %s") % (def.title if def.title.begins_with("The ") else def.title.to_lower()))
		if hit and def.venom > 0.0:
			(victim.get_parent() as World).gameplay.tonics.poison(def.venom)


func _die() -> void:
	super()
	_shape.set_deferred("disabled", false)


## A dead animal turns over and drifts up, so what it is worth is not lost in the dark.
func _rest(delta: float) -> void:
	_dead_time += delta
	_flash = maxf(_flash - delta * 4.0, 0.0)
	for mi in _meshes:
		mi.set_instance_shader_parameter("flash", _flash)
	pitch = lerpf(pitch, 0.0, clampf(delta, 0.0, 1.0))
	roll = lerpf(roll, 0.35, clampf(delta * 0.5, 0.0, 1.0))
	var p := global_position
	if not butchered:
		p.y = move_toward(p.y, -back * 0.35 + sin(_dead_time * 1.1 + _bob) * 0.08, delta * (0.55 if _dead_time > 1.5 else 0.0))
	else:
		p.y -= delta * 0.9
	global_position = p
	_pose()
	if butchered and _dead_time > 1.5 and p.y < -16.0 or _dead_time > CARCASS_SECONDS and p.distance_to(eco.focus) > 60.0:
		queue_free()


func interact_prompt(player: Node) -> String:
	return super(player)


func interact_hold() -> float:
	return clampf(0.8 + length * 0.14, 0.9, 3.5)


## Goods drift beside the carcass, within reach of a swimmer.
func interact(player: Player) -> void:
	if not dead or butchered:
		return
	butchered = true
	remove_from_group("interactable")
	var g := (player.get_parent() as World).gameplay
	var i := 0
	for id: StringName in def.drops:
		var d: Vector3 = def.drops[id]
		if randf() > d.z:
			continue
		var s := ItemStack.make(id, randi_range(int(d.x), int(d.y)), clampf(randfn(0.62, 0.15), 0.1, 1.0))
		if not s.def().two_handed:
			g.collect(s)
		if s.count > 0:
			var side := player.global_position + Vector3(cos(i * 2.4), 0.9, sin(i * 2.4)) * Vector3(1.3, 1, 1.3)
			g.drop_stack(s, side, true)
		i += 1
