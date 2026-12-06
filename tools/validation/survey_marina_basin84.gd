extends SceneTree
# Grid sampler for planning urban infill without building in open sea,
# landscaping that already has a purpose, road lanes, or actual structures.
var zone := Rect2(990,790,685,620)
func _initialize()->void: run.call_deferred()
func run()->void:
	change_scene_to_file("res://scenes/island/unhinged.tscn")
	await scene_changed
	var world:=current_scene
	await physics_frame
	await physics_frame
	var land:Node3D=world.island
	var roads:Array=[]
	for pts:PackedVector2Array in land.road_segments:
		var candidate:=false
		for p in pts:
			if zone.grow(72.).has_point(p):
				candidate=true
				break
		if candidate: roads.append(pts)
	var state:PhysicsDirectSpaceState3D=world.stage.get_world_3d().direct_space_state
	var grid:=[]
	var seen:=0
	var map_path:=OS.get_environment("FOUNDRY_GAP_JSON")
	for rz in range(0,ceili(zone.size.y/9.)):
		var row:=[]
		for rx in range(0,ceili(zone.size.x/9.)):
			var q:=zone.position+Vector2(rx,rz)*9.
			var h:float=land.ground(q)
			if h<1.04 or h>13.:
				row.append([0,q.x,q.y,h,0.])
				continue
			var curb:=INF
			for p:PackedVector2Array in roads:
				for i in range(1,p.size()):
					curb=minf(curb,q.distance_to(Geometry2D.get_closest_point_to_segment(q,p[i-1],p[i])))
			var ray:=PhysicsRayQueryParameters3D.create(Vector3(q.x,h+130,q.y),Vector3(q.x,h-.64,q.y),1)
			var roof:=state.intersect_ray(ray)
			var groundable:=false
			if not roof.is_empty():
				var cap:Vector3=roof.position
				groundable=cap.y-h<2.8
			var reservation:bool=land.point_reserved(q,.9)
			var form:=1 if not groundable else (2 if land.is_road_lane(q,1.08) else (3 if reservation else (4 if curb<38. else 5)))
			seen+=int(form==4)
			row.append([form,q.x,q.y,h,curb])
		grid.append(row)
	var file:=FileAccess.open(map_path,FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify({"origin":[zone.position.x,zone.position.y],"stride":9.0,
			"kind":{"0":"shore or grade","1":"structure","2":"road","3":"reserved","4":"exposed near a road","5":"farther from road"},"grid":grid}))
	print("MARINA_GAP_GRID empty near roads=",seen," and ",grid.size()," row samples")
	quit(0 if seen>0 and file else 1)
