extends RefCounted

var graph := AStar3D.new()
var sample_ids: Dictionary = {}

func scan(actor: CharacterBody3D, include_live_obstacles := false) -> void:
	graph.clear()
	sample_ids.clear()
	var space := actor.get_world_3d().direct_space_state
	var span := 0.8
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.40
	capsule.height = 1.55
	var shape := PhysicsShapeQueryParameters3D.new()
	shape.shape = capsule
	shape.collision_mask = actor.collision_mask | 1 if include_live_obstacles else 1
	shape.exclude = [actor.get_rid()]
	for z in range(119, 269):
		for x in range(-34, 146):
			var grid := Vector2i(x, z)
			var origin := Vector3(x * span, 4.4, z * span)
			var ray := PhysicsRayQueryParameters3D.create(origin, origin - Vector3.UP * 5, 1, shape.exclude)
			var ground := space.intersect_ray(ray)
			if ground.is_empty() or ground.normal.y < 0.72:
				continue
			var foot: Vector3 = ground.position
			shape.transform = Transform3D(Basis.IDENTITY, foot + Vector3.UP * 0.98)
			if not space.intersect_shape(shape, 1).is_empty():
				continue
			var id := graph.get_available_point_id()
			graph.add_point(id, foot)
			sample_ids[grid] = id
	for grid: Vector2i in sample_ids:
		var id: int = sample_ids[grid]
		var a := graph.get_point_position(id)
		for direction in [Vector2i.RIGHT, Vector2i.DOWN, Vector2i(1, 1), Vector2i(-1, 1)]:
			var id_b: int = sample_ids.get(grid + direction, -1)
			if id_b == -1:
				continue
			var b := graph.get_point_position(id_b)
			if absf(a.y - b.y) > 0.56:
				continue
			shape.transform.origin = (a + b) * 0.5 + Vector3.UP * 1.0
			if space.intersect_shape(shape, 1).is_empty():
				graph.connect_points(id, id_b)

func find(from: Vector3, to: Vector3) -> Array[Vector2]:
	var route: Array[Vector2] = []
	if graph.get_point_count() == 0:
		return route
	var start := graph.get_closest_point(from)
	var end := graph.get_closest_point(to)
	var path := graph.get_point_path(start, end)
	if path.is_empty():
		print("GRAPH ",graph.get_point_count()," endpoints ",graph.get_point_position(start)," ",graph.get_point_connections(start)," / ",graph.get_point_position(end)," ",graph.get_point_connections(end))
		print("CONNECT ",component(start)," vs ",component(end))
	for i in range(1, path.size()):
		var point := Vector2(path[i].x, path[i].z)
		if i + 1 == path.size() or not (path[i] - path[i-1]).slide(Vector3.UP).is_equal_approx((path[i+1] - path[i]).slide(Vector3.UP)):
			route.append(point)
	return route


func component(start: int) -> String:
	var pending: Array[int] = [start]
	var found: Dictionary = {start: true}
	var bounds := AABB(graph.get_point_position(start), Vector3.ZERO)
	while not pending.is_empty():
		var id: int = pending.pop_back()
		bounds = bounds.expand(graph.get_point_position(id))
		for link: int in graph.get_point_connections(id):
			if not found.has(link):
				found[link] = true
				pending.append(link)
	return "%s %s" % [found.size(), bounds]
