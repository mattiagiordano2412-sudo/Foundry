extends RefCounted

const BLOCK_SIZE := 16

var points := PackedVector2Array()
var blocks: Array[Rect2] = []
var last_checked_points := 0

func set_points(route: PackedVector2Array) -> void:
	points = route
	blocks.clear()
	for start in range(0,points.size(),BLOCK_SIZE):
		var bounds := Rect2(points[start],Vector2.ZERO)
		var stop := mini(start+BLOCK_SIZE,points.size())
		for i in range(start+1,stop):
			bounds = bounds.expand(points[i])
		blocks.append(bounds)

func closest(query: Vector2, hint := 0) -> int:
	last_checked_points = 0
	if points.is_empty():
		return 0
	var best := clampi(hint,0,points.size()-1)
	var distance := query.distance_squared_to(points[best])
	last_checked_points = 1
	for block in blocks.size():
		var bounds := blocks[block]
		var lower_bound := query.distance_squared_to(query.clamp(bounds.position,bounds.end))
		# Use a strict comparison so equal distances still resolve to the first point.
		if lower_bound>distance:
			continue
		var start := block*BLOCK_SIZE
		var stop := mini(start+BLOCK_SIZE,points.size())
		last_checked_points += stop-start
		for i in range(start,stop):
			var candidate := query.distance_squared_to(points[i])
			if candidate<distance or (candidate==distance and i<best):
				distance = candidate
				best = i
	return best
