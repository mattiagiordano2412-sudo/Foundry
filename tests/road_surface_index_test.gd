extends SceneTree

const Surfaces := preload("res://scripts/vehicles/road_surface.gd")
var old_checks := 0

func _initialize() -> void:
	call_deferred(&"run")

func full_scan(data: RefCounted,point: Vector2) -> bool:
	for road in data.lanes:
		if not road.bounds.has_point(point):
			continue
		var line: PackedVector2Array = road.points
		for i in range(1,line.size()):
			old_checks += 1
			if Geometry2D.get_closest_point_to_segment(point,line[i-1],line[i]).distance_to(point)<road.radius:
				return false
	for outline in data.paving:
		if Geometry2D.is_point_in_polygon(point,outline):
			return false
	return true

func run() -> void:
	var surfaces := Surfaces.new()
	var road := PackedVector2Array()
	for i in 950:
		var t := float(i)*.041
		road.append(Vector2(154*sin(t*.71),4.4*t+82*cos(t*.71)))
	surfaces.record_lane(road,11.8)
	surfaces.record_lane(PackedVector2Array([Vector2(-188,-4),Vector2(190,-4)]),6)
	surfaces.paving.append(PackedVector2Array([Vector2(189,15),Vector2(204,15),Vector2(204,29),Vector2(189,29)]))
	var checked := 0
	var mismatch := 0
	for i in 1250:
		var point := road[(i*17)%road.size()]+Vector2(sin(i*.17)*17,cos(i*.31)*18)
		var expected := full_scan(surfaces,point)
		var actual := surfaces.is_dirt(Vector3(point.x,0,point.y))
		checked += surfaces.last_segment_checks
		mismatch += int(actual!=expected)
	var asphalt := not surfaces.is_dirt(Vector3(0,0,-4))
	var exact_edge := surfaces.is_dirt(Vector3(-187,0,-1))
	var plaza := not surfaces.is_dirt(Vector3(198,0,22))
	var outside := surfaces.is_dirt(Vector3(210,0,22))
	var percent := 100.0*float(checked)/maxf(1,old_checks)
	var passes := mismatch==0 and asphalt and exact_edge and plaza and outside and percent<22.0
	print("%s road surface matches full scan (mismatches %d, boundary %s, paving %s); segment checks %d / %d (%.1f%%)" %
		["PASS" if passes else "FAIL",mismatch,exact_edge,plaza,checked,old_checks,percent])
	quit(0 if passes else 1)
