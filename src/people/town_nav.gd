class_name TownNav
extends RefCounted
## Walkable area of the property, baked at runtime from the ground and the collision shapes of the buildings.
## Doors (group "interactable") are left out, so people path through them and open them on the way.

signal ready_to_walk

const HALF := 90.0
const CELL := 0.15

var map := RID()
var baked := false
var _region := RID()
var _mesh := NavigationMesh.new()


func _open_map() -> void:
	map = NavigationServer3D.map_create()
	NavigationServer3D.map_set_cell_size(map, CELL)
	NavigationServer3D.map_set_cell_height(map, CELL)
	NavigationServer3D.map_set_use_async_iterations(map, false)
	NavigationServer3D.map_set_active(map, true)
	_region = NavigationServer3D.region_create()
	NavigationServer3D.region_set_map(_region, map)


func bake(data: WorldData, root: Node3D, more: Array[Node3D] = []) -> void:
	if map.is_valid():   # Something was built: the same map with a new mesh.
		_mesh = NavigationMesh.new()
	else:
		_open_map()
	_mesh.cell_size = CELL
	_mesh.cell_height = CELL
	_mesh.agent_radius = 0.3
	_mesh.agent_height = 1.8
	_mesh.agent_max_climb = 0.46
	_mesh.agent_max_slope = 42.0
	_mesh.region_min_size = 6.0
	var c := data.settlement
	var geo := NavigationMeshSourceGeometryData3D.new()
	var faces := PackedVector3Array()
	var step := 2.0
	var n := int(HALF * 2.0 / step)
	for iz in n:
		for ix in n:
			var x := c.x - HALF + ix * step
			var z := c.z - HALF + iz * step
			var q: Array[Vector3] = []
			for o: Vector2 in [Vector2(0, 0), Vector2(step, 0), Vector2(step, step), Vector2(0, step)]:
				q.append(Vector3(x + o.x, data.height_at(x + o.x, z + o.y), z + o.y))
			faces.append_array([q[0], q[1], q[2], q[0], q[2], q[3]])
	geo.add_faces(faces, Transform3D.IDENTITY)
	var bodies: Array[Node] = root.find_children("*", "StaticBody3D", true, false)
	for extra in more:
		bodies.append_array(extra.find_children("*", "StaticBody3D", true, false))
	for body: StaticBody3D in bodies:
		if body.is_in_group("interactable") or body is AnimatableBody3D:
			continue
		for cs: CollisionShape3D in body.find_children("*", "CollisionShape3D", true, false):
			if cs.shape == null or cs.disabled:
				continue
			var t := cs.global_transform
			if cs.shape is ConcavePolygonShape3D:
				geo.add_faces((cs.shape as ConcavePolygonShape3D).get_faces(), t)
			elif cs.shape is ConvexPolygonShape3D:
				var points := (cs.shape as ConvexPolygonShape3D).points
				var box := AABB(points[0], Vector3.ZERO)
				for q in points:
					box = box.expand(q)
				var solid := BoxMesh.new()
				solid.size = box.size
				geo.add_mesh_array(solid.get_mesh_arrays(), t * Transform3D(Basis.IDENTITY, box.get_center()))
			else:
				geo.add_mesh_array(_shape_mesh(cs.shape).get_mesh_arrays(), t)
	NavigationServer3D.bake_from_source_geometry_data_async(_mesh, geo, _on_baked)


func _shape_mesh(s: Shape3D) -> PrimitiveMesh:
	if s is BoxShape3D:
		var b := BoxMesh.new()
		b.size = (s as BoxShape3D).size
		return b
	var m := CylinderMesh.new()
	m.radial_segments = 8
	m.rings = 0
	var r := 0.3
	if s is CylinderShape3D or s is CapsuleShape3D:
		r = s.get("radius")
		m.height = s.get("height")
	elif s is SphereShape3D:
		r = s.get("radius")
		m.height = r * 2.0
	m.top_radius = r
	m.bottom_radius = r
	return m


func _on_baked() -> void:
	NavigationServer3D.region_set_navigation_mesh(_region, _mesh)
	NavigationServer3D.map_force_update(map)
	baked = true
	ready_to_walk.emit.call_deferred()


## Nearest walkable point on the ground around p.
func snap(p: Vector3) -> Vector3:
	var q := NavigationServer3D.map_get_closest_point(map, p) if baked else p
	return q if q.distance_to(p) < 6.0 else p


func free_map() -> void:
	for r in [_region, map]:
		if r.is_valid():
			NavigationServer3D.free_rid(r)
	_region = RID()
	map = RID()
	baked = false
