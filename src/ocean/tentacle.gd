class_name Tentacle
extends Node3D
## One arm of the kraken: 30 m, 16 bones, bent by code. A few curves describe what it wants (sway, raise, slam, wrap,
## trail); the points of the arm follow them with a delay that grows towards the tip, and never stretch.

enum Act { TRAIL, RISE, SWAY, RAISE, SLAM, REST, WRAP, SEVERED, SINK }

const POINTS := 17
const GIRTH := 1.5                 ## The model is 20 m long, the arm half as long again.
const SEG := 1.25 * GIRTH
const HEALTH := 55.0

var act := Act.TRAIL
var clock := 0.0
var health := HEALTH
var root := Vector3.ZERO           ## Where it leaves the body, world space. Set by Kraken.
var out := Vector3.RIGHT           ## Away from the body.
var post := Vector3.ZERO           ## Where it breaks the surface when it is up.
var mark := Vector3.ZERO           ## Where a slam comes down, or who is being wrapped.
var phase := randf() * TAU
var pts := PackedVector3Array()
var near := true
var _want := PackedVector3Array()
var _skel: Skeleton3D
var _rest: Array[Basis] = []
var _bones := PackedInt32Array()
var _high: Node3D
var _low: Node3D
var _skel_low: Skeleton3D
var _meshes: Array[MeshInstance3D] = []
var flash := 0.0


func _init() -> void:
	top_level = true
	_high = _load("kraken_arm")
	_low = _load("kraken_arm_low")
	_skel = _high.find_children("*", "Skeleton3D", true, false)[0]
	_skel_low = _low.find_children("*", "Skeleton3D", true, false)[0]
	for i in 16:
		var b := _skel.find_bone("b%d" % i)
		_bones.append(b)
		_rest.append(_skel.get_bone_global_rest(b).basis)
	pts.resize(POINTS)
	_want.resize(POINTS)
	for i in POINTS:
		pts[i] = Vector3(0, -i * SEG, 0)


func _load(id: String) -> Node3D:
	var m: Node3D = (load("res://assets/models/creatures/%s.glb" % id) as PackedScene).instantiate()
	MaterialLibrary.apply(m)
	for a in m.find_children("*", "AnimationPlayer", true, false):
		(a as AnimationPlayer).stop()
		(a as AnimationPlayer).active = false
	for mi: MeshInstance3D in m.find_children("*", "MeshInstance3D", true, false):
		mi.custom_aabb = AABB(Vector3.ONE * -34.0, Vector3.ONE * 68.0)
		_meshes.append(mi)
	add_child(m)
	return m


func start(at: Vector3) -> void:
	root = at
	for i in POINTS:
		pts[i] = at + (out * 0.7 - Vector3.UP * 0.7) * SEG * i


func go(a: Act) -> void:
	if act == Act.SEVERED and a != Act.SINK:
		return
	act = a
	clock = 0.0


func is_up() -> bool:
	return act in [Act.SWAY, Act.RAISE, Act.SLAM, Act.REST, Act.WRAP]


func alive() -> bool:
	return act != Act.SEVERED and act != Act.SINK


## Distance from a point to the arm, and where on the arm that is.
func nearest(p: Vector3) -> Vector3:
	var best := pts[0]
	for i in POINTS - 1:
		var q := Geometry3D.get_closest_point_to_segment(p, pts[i], pts[i + 1])
		if q.distance_squared_to(p) < best.distance_squared_to(p):
			best = q
	return best


func hit(amount: float) -> bool:
	if not alive():
		return false
	health -= amount
	flash = 1.0
	if health <= 0.0:
		go(Act.SEVERED)
		return true
	return false


func _bezier(a: Vector3, b: Vector3, c: Vector3, d: Vector3, t: float) -> Vector3:
	return a.bezier_interpolate(b, c, d, t)


## The curve the arm would like to have now.
func _shape(delta: float) -> void:
	clock += delta
	phase += delta
	var up := Vector3.UP
	var s1 := sin(phase * 1.1)
	var s2 := cos(phase * 0.83 + 1.3)
	var side := out.cross(up).normalized()
	var a := root
	var b: Vector3
	var c: Vector3
	var d: Vector3
	match act:
		Act.TRAIL, Act.SINK, Act.SEVERED:
			b = a + out * 4.0 - up * 3.0
			c = a + out * 7.0 - up * 12.0 + side * s1 * 2.5
			d = a + out * (5.0 + 2.0 * s2) - up * 24.0 + side * s2 * 3.0
		Act.RISE, Act.SWAY:
			var h := smoothstep(0.0, 3.2, clock) if act == Act.RISE else 1.0
			var foot := post - up * 1.5
			b = foot - up * 3.0
			c = foot + up * (8.5 * h) + side * s1 * 1.2 + out * 0.8
			d = foot + up * (14.0 * h) - out * (3.4 + 1.6 * s2) + side * s1 * 4.0
		Act.RAISE:   # Leans back before the blow. Everybody can see where it will come down.
			var k := smoothstep(0.0, 1.0, clock)
			b = post - up * 3.0
			c = post + up * 9.5 + out * 2.5 * k
			d = post + up * (14.0 + 1.5 * k) + out * 6.5 * k
		Act.SLAM, Act.REST:
			var way := (mark - post) * Vector3(1, 0, 1)
			var end := post + way.limit_length(18.0) * (1.0 + 2.0 / maxf(way.length(), 2.0))
			b = post - up * 2.0
			c = post + up * (2.2 if act == Act.SLAM else 0.9) + way * 0.3
			d = end + up * (0.1 if act == Act.SLAM else -0.25)
		Act.WRAP:
			for i in POINTS:   # Reaches the victim and winds round it.
				var t := i / 16.0
				if t < 0.55:
					_want[i] = a.lerp(mark, t / 0.55) + side * sin(t * 6.0) * 1.0
				else:
					var w := (t - 0.55) * 26.0 + phase * 0.6
					_want[i] = mark + Vector3(cos(w), (t - 0.75) * 3.0, sin(w)) * 0.75
			return
	# The first bones run from the body to the surface, the rest follow the curve.
	var under := (a - post).length() if act != Act.TRAIL and act != Act.SINK and act != Act.SEVERED else 0.0
	for i in POINTS:
		var t := i / 16.0
		if under > 0.0:
			var share := clampf(under / 30.0, 0.1, 0.55)
			_want[i] = a.lerp(b, t / share) if t < share else _bezier(b, post, c, d, (t - share) / (1.0 - share))
		else:
			_want[i] = _bezier(a, b, c, d, t)
	if act == Act.SWAY or act == Act.RISE or act == Act.RAISE:   # The tips curl.
		var bend := 0.75 + 0.55 * sin(phase * 0.6 + out.x * 3.0)
		for i in range(9, POINTS):
			var u := (i - 8) / 8.0
			_want[i] += (-out * 5.5 * u - up * 7.0 * u * u + side * s2 * 2.0 * u) * bend * (1.0 if act != Act.RAISE else 0.35)


func advance(delta: float) -> void:
	_shape(delta)
	var quick: float = {Act.SLAM: 15.0, Act.RAISE: 4.5, Act.WRAP: 6.0, Act.REST: 5.0}.get(act, 2.6)
	pts[0] = root
	for i in range(1, POINTS):
		var lag := quick * lerpf(1.6, 0.62, i / 16.0)
		var p := pts[i].lerp(_want[i], 1.0 - exp(-delta * lag))
		pts[i] = pts[i - 1] + (p - pts[i - 1]).normalized() * SEG
	if near:
		_bend()
	flash = maxf(flash - delta * 3.0, 0.0)
	for mi in _meshes:
		mi.set_instance_shader_parameter("flash", flash)


## Turns the points into bone poses. The suckers keep facing inwards: the side vector is carried along the arm.
func _bend() -> void:
	global_transform = Transform3D(Basis.IDENTITY, pts[0])
	var low := false
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	if cam:
		low = cam.global_position.distance_to(pts[8]) > 95.0
	_high.visible = not low
	_low.visible = low
	var sk := _skel_low if low else _skel
	var front := -out
	var prev := Transform3D.IDENTITY
	for i in 16:
		var y := (pts[i + 1] - pts[i]).normalized()
		front = (front - y * front.dot(y))
		front = front.normalized() if front.length_squared() > 0.001 else y.cross(Vector3.RIGHT).normalized()
		var frame := Basis(y.cross(front), y, front).scaled(Vector3.ONE * GIRTH) * _rest[i]
		var pose := Transform3D(frame, pts[i] - pts[0])
		var parent := sk.get_bone_parent(_bones[i])
		var base := prev if i > 0 else (sk.get_bone_global_pose(parent) if parent >= 0 else Transform3D.IDENTITY)
		sk.set_bone_pose(_bones[i], base.affine_inverse() * pose)
		prev = pose
