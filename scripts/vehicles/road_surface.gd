extends RefCounted

const HoodLayout := preload("res://assets/environment/hood/layout.gd")
var lanes: Array[Dictionary] = []
var paving: Array[PackedVector2Array] = []

func setup(town_map: Node3D) -> void:
	record_features(town_map.map_features)
	for road in HoodLayout.GEOMETRY.roads:
		var points := PackedVector2Array()
		for point in road[1]:
			var world: Vector3 = town_map.district.to_global(Vector3(point[0],0,-point[1]))
			points.append(Vector2(world.x,world.z))
		record_lane(points,road[0])

func record_features(features: Array[Dictionary]) -> void:
	for feature in features:
		if feature.kind=="roads":
			record_lane(feature.points,feature.width)
		elif feature.kind=="paving":
			paving.append(feature.outline)

func record_lane(points: PackedVector2Array, width: float) -> void:
	var bounds := Rect2(points[0],Vector2.ZERO)
	for point in points:
		bounds = bounds.expand(point)
	lanes.append({"points":points,"radius":width*.5,"bounds":bounds.grow(width*.5)})

func is_dirt(world: Vector3) -> bool:
	if lanes.is_empty():
		return false
	var point := Vector2(world.x,world.z)
	for road in lanes:
		if not road.bounds.has_point(point):
			continue
		var points: PackedVector2Array = road.points
		for index in range(1,points.size()):
			if Geometry2D.get_closest_point_to_segment(point,points[index-1],points[index]).distance_to(point)<road.radius:
				return false
	for pad in paving:
		if Geometry2D.is_point_in_polygon(point,pad):
			return false
	return true
