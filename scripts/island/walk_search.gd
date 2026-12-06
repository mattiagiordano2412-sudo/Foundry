extends RefCounted
## Broad phase only. Projection and tie order are identical to the full scan.
const CHUNK := 12
var chunks: Array[Dictionary] = []
var count := 0

func update(routes: Array) -> void:
	while count<routes.size():
		var route: PackedVector2Array=routes[count]
		for start in range(1,route.size(),CHUNK):
			var end:=mini(start+CHUNK,route.size())
			var box:=Rect2(route[start-1],Vector2.ZERO)
			for i in range(start,end): box=box.expand(route[i])
			chunks.append({"route":route,"start":start,"end":end,"bounds":box.grow(.001)})
		count+=1

func search(routes: Array, point: Vector2, cutoff := INF, stop_on_any := false) -> Vector2:
	update(routes)
	var best:=cutoff
	var found:=Vector2.INF
	for chunk in chunks:
		var box: Rect2=chunk.bounds
		if point.distance_squared_to(point.clamp(box.position,box.end))>=best: continue
		var route: PackedVector2Array=chunk.route
		for i in range(chunk.start,chunk.end):
			var projected:=Geometry2D.get_closest_point_to_segment(point,route[i-1],route[i])
			var d:=point.distance_squared_to(projected)
			if d<best:
				if stop_on_any: return projected
				best=d
				found=projected
	return found
