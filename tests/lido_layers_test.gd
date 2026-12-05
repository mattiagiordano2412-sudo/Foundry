extends SceneTree
var failures:=0
func _initialize() -> void: run.call_deferred()
func expect(ok: bool,msg:String) -> void:
	print(("PASS " if ok else "FAIL "),msg)
	failures+=int(not ok)
func drive(s: Node,points: PackedVector2Array,max_ticks: int) -> bool:
	if points.size()<2:
		return false
	var car:SandboxVehicle=s.fleet.cars[0]
	var parked:=car.spawn_pose
	var first:=points[0]
	var heading:=first.direction_to(points[1])
	var surface_y: float=s.island.ground(first)
	car.park_at(Vector3(first.x,surface_y+.23,first.y),atan2(heading.x,heading.y))
	s.fleet.enter(car)
	for k in 9:await physics_frame
	var index:=1
	var stalled:=0
	var from:=car.global_position
	for tick in max_ticks:
		var here:=Vector2(car.global_position.x,car.global_position.z)
		while index<points.size() and here.distance_to(points[index])<2.6:
			index+=1
		if index>=points.size():
			break
		var forward:=here.direction_to(points[index])
		var steer:float=-angle_difference(car.rotation.y,atan2(forward.x,forward.y))*2.7
		var target:=lerpf(7.7,4.4,minf(1.0,absf(steer)))
		s.control.stick=Vector2(clampf(steer,-.94,.94),-clampf((target-car.speed)*.43,0,.92))
		stalled=stalled+1 if car.speed<.18 else 0
		if stalled>150 or car.global_position.y<-1.30:
			break
		await physics_frame
	print("LIDO_DRIVE reached=",index>=points.size()," from ",from," to ",car.global_position)
	if index<points.size():
		for j in car.get_slide_collision_count():
			var hit:=car.get_slide_collision(j)
			print(hit.get_collider().get_path()," / ",hit.get_normal())
	s.control.stick=Vector2.ZERO
	s.fleet.leave_to(s.home)
	car.transform=parked
	car.spawn_pose=parked
	return index>=points.size()
func run() -> void:
	change_scene_to_file("res://scenes/island/unhinged.tscn")
	await scene_changed
	var s:=current_scene
	var land:Node3D=s.island
	var lido:Node3D=land.get_node("ConnectedLido")
	var skyline:Dictionary=land.get_meta("lido_cityfront",{})
	var set_count:=int(lido.get_meta("beach_sets",0))
	var trees:=int(lido.get_meta("belt_trees",0))
	var street:PackedVector2Array=skyline.get("boulevard",PackedVector2Array())
	expect(skyline.get("towers",0)>=7 and skyline.get("low_fronts",0)>=8,
		"two layers of actual occupied frontage: %s midrise, %s street fronts" % [skyline.get("towers"),skyline.get("low_fronts")])
	expect(trees>=90 and set_count>=75,
		"park belt and groups on the beach, not a few scattered props: %s trees, %s seats" % [trees,set_count])
	await physics_frame
	await physics_frame
	var space:PhysicsDirectSpaceState3D=s.stage.get_world_3d().direct_space_state
	var misses:=0
	var metres:=0.0
	for i in range(1,street.size()):
		metres+=street[i].distance_to(street[i-1])
		var q:=street[i].lerp(street[i-1],.5)
		var p:Vector3=land.at(q)
		var top:=space.intersect_ray(PhysicsRayQueryParameters3D.create(p+Vector3.UP*2.7,p+Vector3.UP*.43,1))
		misses+=int(not land.is_road_lane(q) or not top.is_empty())
		if not top.is_empty():
			print("BOULEVARD HIT ",top.collider.get_path()," ",q)
	expect(metres>250 and misses==0,"new road loop is continuous and clear: %.2f m, %s obstructions" % [metres,misses])
	expect(s.civilians.all_activity_sites.has("Padiglione del Sale") and s.civilians.all_activity_sites.has("Arenile del Lido 03"),"beach spaces are registered in the same civilian system")
	expect(s.fleet.cars.size()==30,"parking inventory remains intact")
	expect(await drive(s,street,5200),"drive the whole coastal avenue with normal vehicle input")
	street.reverse()
	expect(await drive(s,street,5200),"return down the coastal avenue")
	print("LIDO_LAYERS_RESULT failures=",failures)
	unload_current_scene()
	await process_frame
	quit(failures)
