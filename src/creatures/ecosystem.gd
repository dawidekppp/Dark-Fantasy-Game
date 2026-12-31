class_name Ecosystem
extends Node3D
## Keeps the land populated. The world seed decides which group lives in which cell; groups become nodes near the
## player and are forgotten again behind them. Only losses are stored, and they recover after some days.

signal heavy_step(at: Vector3, strength: float)
signal creature_hit(creature: Creature)
signal creature_died(creature: Creature)
signal thrust(from: Vector3, dir: Vector3, reach: float, hits: Array[Creature])   ## Struck under water. Ocean adds the fish.

const CELL := 150.0
const RANGE := 215.0
const FORGET := 290.0
const LIMIT := 48
const RECOVERY_DAYS := 4
## Places that always have an owner: place type -> species by biome ("" = anywhere).
const DENS := {
	nest = {WorldData.Biome.FROZEN: &"hoarback", WorldData.Biome.SWAMP: &"fenmaw", -1: &"ashback"},
	castle = {-1: &"hollow"}, lab_ruin = {-1: &"hollow"}, lost_village = {-1: &"wolf"},
}
const SMALL: Array[StringName] = [&"rabbit", &"raven", &"gull", &"crab", &"fox", &"rat"]

var data: WorldData
var env: EnvironmentController
var player: Player
var player_present := true          ## False hides the player from all creatures (tests, cutscenes).
var player_noise := 1.0             ## 0.5 when creeping, 1.35 when sprinting.
var player_lit := false
var night := false
var now := 0.0
var focus := Vector3.ZERO
var creatures: Array[Creature] = []
var active := true
var guarded := 0.0                  ## Predators keep this much further away from the village (road watch).

var hushed: Array[Vector3] = []     ## x, z, radius of places where the animals have left. Set by Giants.
var giants: Giants                  ## Only on expeditions.
var boldness := 1.0                 ## Above 1 there are more dangerous animals and fewer empty places (deep expeditions).

var _herds: Dictionary[String, Herd] = {}
var _losses := {}                   ## herd key -> [dead, day]
var _timer := 0.0
var _first := true


func setup(world: WorldData, who: Player, environment: EnvironmentController) -> void:
	data = world
	player = who
	env = environment


func _physics_process(delta: float) -> void:
	if data == null or not active:
		return
	now += delta
	focus = player.global_position
	var v := Vector2(player.velocity.x, player.velocity.z).length()
	night = env.is_night()
	player_lit = player.lantern_on
	player_noise = lerpf(0.5, 1.0, smoothstep(1.0, 4.0, v)) + 0.35 * smoothstep(5.0, 7.0, v)
	if night:
		player_noise *= 1.15 if player_lit else 0.75
	_timer -= delta
	if _timer <= 0.0:
		_timer = 0.6
		refresh()


## Adds groups that belong near the player and drops the ones left behind.
func refresh() -> void:
	for key: String in _herds.keys():
		var h := _herds[key]
		var at := h.centre()
		if Vector2(at.x - focus.x, at.z - focus.z).length() > FORGET or (h.members.is_empty() and h.birds.is_empty()):
			if Vector2(at.x - focus.x, at.z - focus.z).length() > FORGET:
				for m in h.members:
					m.queue_free()
				for b in h.birds:
					b.queue_free()
				_herds.erase(key)
	var cx := floori(focus.x / CELL)
	var cz := floori(focus.z / CELL)
	var added := 0
	for z in range(cz - 2, cz + 3):
		for x in range(cx - 2, cx + 3):
			for slot in 2:
				var key := "%d,%d,%d" % [x, z, slot]
				if _herds.has(key) or creatures.size() >= LIMIT or (added > 0 and not _first):
					continue
				if _spawn(key, Vector2i(x, z), slot):
					added += 1
	_dens()
	_first = false


func _dens() -> void:
	for p in data.pois:
		if (not DENS.has(p.type) and not p.has("den")) or (p.has("item")) or _herds.has("den:" + p.id) or creatures.size() >= LIMIT:
			continue
		var away := Vector2(p.x - focus.x, p.z - focus.z).length()
		if away > RANGE - 45.0 or away < 45.0:
			continue
		var owners: Dictionary = DENS.get(p.type, {})
		var def := Species.of(StringName(p.den) if p.has("den") else owners.get(data.biome_at(p.x, p.z), owners[-1]))
		if def.hours == SpeciesDef.Hours.NIGHT and not night and p.has("den_day"):
			def = Species.of(StringName(p.den_day))
		var key: String = "den:" + p.id
		var count := maxi(def.group.x, 1) + (1 if p.type == "lost_village" else 0) + int(p.get("den_count", 1)) - 1
		if _losses.has(key):
			if env.day - int(_losses[key][1]) >= RECOVERY_DAYS * 2:
				_losses.erase(key)
			else:
				count -= int(_losses[key][0])
		if count <= 0 or (def.hours == SpeciesDef.Hours.NIGHT and not night):
			continue
		var rng := RandomNumberGenerator.new()
		rng.seed = hash([data.world_seed, key])
		var side := Vector2.from_angle(rng.randf() * TAU) * 13.0
		spawn_group(def, Vector3(p.x + side.x, data.height_at(p.x + side.x, p.z + side.y), p.z + side.y), count, key, rng)


func _spawn(key: String, cell: Vector2i, slot: int) -> bool:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([data.world_seed, cell, slot, "fauna"])
	var x := (cell.x + rng.randf_range(0.15, 0.85)) * CELL
	var z := (cell.y + rng.randf_range(0.15, 0.85)) * CELL
	# Groups wander between a few places over the day.
	var move := RandomNumberGenerator.new()
	move.seed = hash([data.world_seed, cell, slot, env.day, int(env.hour / 6.0)])
	x += move.randf_range(-35, 35)
	z += move.randf_range(-35, 35)
	var away := Vector2(x - focus.x, z - focus.z).length()
	if away > RANGE or away < (30.0 if _first else 75.0) or absf(x) > 3900.0 or absf(z) > 3900.0 or data.rim_at(x, z) > -60.0:
		return false
	var h := data.height_at(x, z)
	var def := _choose(rng, x, z, h, slot)
	if def == null or is_hushed(x, z) and rng.randf() < 0.85:
		return false
	var home := Vector3(x, h, z)
	if data.water_level_at(x, z, h) > h + 0.25 and not def.swims:
		return false
	if data.normal_at(x, z, 4.0).y < (0.72 if def.id == &"goat" else 0.85):
		return false
	var count := rng.randi_range(def.group.x, def.group.y)
	if _losses.has(key):
		if env.day - int(_losses[key][1]) >= RECOVERY_DAYS:
			_losses.erase(key)
		else:
			count -= int(_losses[key][0])
	if count <= 0:
		return false
	spawn_group(def, home, count, key, rng)
	return true


## Creates a group at a place. Also used by tests and scripted encounters.
func spawn_group(def: SpeciesDef, home: Vector3, count: int, key := "", rng := RandomNumberGenerator.new()) -> Herd:
	var herd := Herd.new()
	herd.key = key if key != "" else "x%d" % (_herds.size() + randi() % 100000)
	herd.def = def
	herd.home = home
	_herds[herd.key] = herd
	var spread := 2.0 + def.radius * 4.0
	for i in count:
		var a := rng.randf() * TAU
		var r := spread * sqrt(float(i)) + rng.randf()
		var p := home + Vector3(cos(a) * r, 0, sin(a) * r)
		p.y = data.height_at(p.x, p.z)
		p.y = maxf(p.y, data.water_level_at(p.x, p.z, p.y) - 0.4)
		var model: StringName = def.models[i % def.models.size()]
		if def.temper == SpeciesDef.Temper.BIRD:
			var b := Bird.new()
			b.position = p
			b.setup(def, model, data, self, herd)
			add_child(b)
			herd.birds.append(b)
			continue
		var c := Creature.new()
		c.setup(def, model, data, self, herd, rng.randf_range(0.9, 1.12))
		add_child(c)
		c.place(p + Vector3(0, 0.05, 0), rng.randf() * TAU)
		c.died.connect(_on_died)
		c.tree_exiting.connect(func() -> void:
			creatures.erase(c)
			herd.members.erase(c))
		herd.members.append(c)
		creatures.append(c)
	return herd


## Weighted pick among the species that fit this spot, hour and distance from people. Null means an empty place.
func _choose(rng: RandomNumberGenerator, x: float, z: float, h: float, slot: int) -> SpeciesDef:
	var roll := rng.randf()
	var rare := rng.randf()
	var settle := Vector2(x - data.settlement.x, z - data.settlement.z).length()
	var biome := data.biome_at(x, z, h)
	var total := 0.0
	var fits: Array[Array] = []
	for def: SpeciesDef in Species.all().values():
		if def.is_giant() or (def.id in SMALL) != (slot == 1) or settle < def.settlement_distance + (guarded if def.damage > 0.0 else 0.0) or h < def.altitude.x or h > def.altitude.y:
			continue
		if (def.hours == SpeciesDef.Hours.NIGHT and not night) or (def.hours == SpeciesDef.Hours.DAY and night) or rare > def.chance:
			continue
		if def.near_water and biome != WorldData.Biome.COAST and h > 1.6 and data.river_at(x, z).x > 20.0:
			continue
		var w := 0.0
		for b: int in def.biomes:
			w += def.biomes[b] * (data.biome_weight(x, z, b) if b < WorldData.LAND_BIOMES else (1.0 if biome == b else 0.0))
		if def.damage > 0.0:
			w *= boldness
		if w > 0.05:
			total += w
			fits.append([def, w])
	var empty := 1.1 / boldness   # Weight of finding nothing.
	roll *= total + empty
	for f in fits:
		roll -= f[1]
		if roll < 0.0:
			return f[0]
	return null


## The hunting ground of something huge: hardly anything else lives there.
func is_hushed(x: float, z: float) -> bool:
	return hushed.any(func(c: Vector3) -> bool: return Vector2(c.x - x, c.y - z).length_squared() < c.z * c.z)


func _on_died(c: Creature) -> void:
	var key := c.herd.key
	if not key.begins_with("x"):
		var l: Array = _losses.get(key, [0, env.day])
		_losses[key] = [int(l[0]) + 1, env.day]
	creature_died.emit(c)


## True when a point is roughly in the middle of the player's view and nothing big hides it.
func player_looks_at(p: Vector3, far := 60.0) -> bool:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return false
	var to := p - cam.global_position
	if to.length() > far or to.normalized().dot(-cam.global_basis.z) < 0.78:
		return false
	var q := PhysicsRayQueryParameters3D.create(cam.global_position, p, 1)
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()


## Player melee: everything alive in a wedge in front takes damage. Returns the creatures that were hit.
func player_strike(from: Vector3, dir: Vector3, reach: float, damage: float) -> Array[Creature]:
	var hits: Array[Creature] = []
	for c in creatures:
		if not is_instance_valid(c) or c.dead or not c.can_be_hit():
			continue
		var to := c.hit_point(from) - from
		var flat := Vector3(to.x, 0, to.z)
		if flat.length() - c.hit_radius() > reach or absf(to.y) > c.def.height + 1.5 or (flat.length() > c.hit_radius() + 0.3 and flat.normalized().dot(dir) < 0.35):
			continue
		var back := not c.def.is_giant() and flat.normalized().dot(c.forward()) > 0.5 and c.brain.target == null   # An unaware animal is hit harder.
		hits.append(c)
		c.take_hit(damage * (2.0 if back else 1.0), player)
		creature_hit.emit(c)
	return hits


## A thrust in the water: a cone along the view. Creatures long as a boat are hit anywhere along the body.
func player_thrust(from: Vector3, dir: Vector3, reach: float, damage: float) -> Array[Creature]:
	var hits: Array[Creature] = []
	for c in creatures:
		if not is_instance_valid(c) or c.dead or not c.can_be_hit():
			continue
		var to := c.nearest_point(from) - from
		var gap := to.length() - c.girth()
		if gap > reach or (gap > 0.4 and to.normalized().dot(dir) < 0.5):
			continue
		hits.append(c)
		c.take_hit(damage, player)
		creature_hit.emit(c)
	thrust.emit(from, dir, reach, hits)
	return hits


## Turns a carcass into goods on the ground. Uses the item system when it is part of the game.
func butcher(c: Creature) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for id: StringName in c.def.drops:
		var d: Vector3 = c.def.drops[id]
		if randf() <= d.z:
			out.append({id = id, count = randi_range(int(d.x), int(d.y))})
	var world := get_parent()
	if "gameplay" in world and world.get("gameplay") and Gear.carried(world.get("gameplay"), &"obsidian_knife"):   # A clean cut wastes nothing.
		for o in out:
			if Items.of(o.id) and Items.of(o.id).food == &"meat" or String(o.id).contains("hide") or String(o.id).contains("pelt"):
				o.count += 1
	if "gameplay" in world and world.get("gameplay") and world.get("gameplay").has_method("drop_item"):
		var i := 0
		for o in out:
			var a := i * 2.4
			world.get("gameplay").call("drop_item", o.id, o.count, c.global_position + Vector3(cos(a) * 0.6, 0.35, sin(a) * 0.6))
			i += 1
	return out


## Removes everything alive, for respawns and tests.
func clear() -> void:
	for h: Herd in _herds.values():
		for m in h.members:
			if is_instance_valid(m):
				m.queue_free()
		for b in h.birds:
			b.queue_free()
	_herds.clear()
	creatures.clear()
	_first = true
	_timer = 0.0


func to_dict() -> Dictionary:
	var d := {losses = _losses}
	if giants:
		d.giants = giants.to_dict()
	return d


func from_dict(d: Dictionary) -> void:
	_losses = d.get("losses", {})
	if giants and d.has("giants"):
		giants.from_dict(d.giants)
