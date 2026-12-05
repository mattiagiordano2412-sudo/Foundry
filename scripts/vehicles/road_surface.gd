extends RefCounted

const HoodLayout := preload("res://assets/environment/hood/layout.gd")
const SEGMENT_BLOCK := 16
var last_segment_checks := 0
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
	var blocks: Array[Rect2] = []
	for start in range(1,points.size(),SEGMENT_BLOCK):
		var block := Rect2(points[start-1],Vector2.ZERO)
		var stop := mini(start+SEGMENT_BLOCK,points.size())
		for i in range(start,stop):
			block = block.expand(points[i])
		# Slight padding keeps this only a conservative rejection test.
		blocks.append(block.grow(width*.5+.001))
	lanes.append({"points":points,"radius":width*.5,"bounds":bounds.grow(width*.5),"blocks":blocks})

func is_dirt(world: Vector3) -> bool:
	last_segment_checks = 0
	if lanes.is_empty():
		return false
	var point := Vector2(world.x,world.z)
	for road in lanes:
		if not road.bounds.has_point(point):
			continue
		var points: PackedVector2Array = road.points
		var blocks: Array[Rect2] = road.blocks
		for block in blocks.size():
			if not blocks[block].has_point(point):
				continue
			var start := 1+block*SEGMENT_BLOCK
			var stop := mini(start+SEGMENT_BLOCK,points.size())
			for i in range(start,stop):
				last_segment_checks += 1
				if Geometry2D.get_closest_point_to_segment(point,points[i-1],points[i]).distance_to(point)<road.radius:
					return false
	for pad in paving:
		if Geometry2D.is_point_in_polygon(point,pad):
			return false
	return true
