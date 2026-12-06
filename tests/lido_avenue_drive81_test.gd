extends SceneTree
var scene:Node
func _initialize()->void: run.call_deferred()
func frames(n:int)->void:
	for i in n:await physics_frame
func drive(car: SandboxVehicle,route: PackedVector2Array,speed: float) -> bool:
	var parking:=car.spawn_pose
	var a:=route[0]
	var direction:=a.direction_to(route[1])
	var roadway:=scene.island.get_world_3d().direct_space_state as PhysicsDirectSpaceState3D
	var surface:=roadway.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(a.x,8.,a.y),Vector3(a.x,-3.3,a.y),1))
	if surface.is_empty():
		print("LIDO81_DRIVE_NO_DECK ",a)
		return false
	car.park_at(surface.position+Vector3.UP*.23,atan2(direction.x,direction.y))
	scene.fleet.enter(car)
	await frames(9)
	var start:=car.global_position
	var prior:=start
	var length:=0.0
	var max_single:=0.0
	var stops:=0
	var next:=1
	for tick in 9600:
		var p := Vector2(car.global_position.x,car.global_position.z)
		var d:=prior.distance_to(car.global_position)
		max_single=maxf(max_single,d)
		length+=d
		prior=car.global_position
		while next<route.size() and p.distance_to(route[next])<2.8:
			next+=1
		if next>=route.size():
			break
		var goal:=route[next]
		var line:=p.direction_to(goal)
		var yaw:=atan2(line.x,line.y)
		var steer:=-angle_difference(car.rotation.y,yaw)*2.65
		var turn:=clampf(absf(steer),0.0,1.0)
		var needed:=lerpf(speed,speed*.62,turn)
		scene.control.stick=Vector2(clampf(steer,-.92,.92),-clampf((needed-car.speed)*.43,0.0,.95))
		stops=stops+1 if car.speed<.18 else 0
		if stops>115 or car.global_position.y<-.50 or current_scene!=scene or scene.fleet.active!=car:
			print("LIDO81_DRIVE_STOP ",p," goal ",goal," stopped ",stops)
			for i in car.get_slide_collision_count():
				var hit:=car.get_slide_collision(i)
				print("  collision ",hit.get_collider().get_path()," at ",hit.get_position())
			break
		await physics_frame
	scene.control.stick=Vector2.ZERO
	print("LIDO81_DRIVE ",snappedf(length,.01),"m max_step=",snappedf(max_single,.001)," reached=",next>=route.size())
	scene.fleet.leave_to(scene.home)
	car.transform=parking
	car.spawn_pose=parking
	return next>=route.size() and max_single<.60


func road_segment(land:Node3D,area:Rect2) -> PackedVector2Array:
	var best:=PackedVector2Array()
	for lane in land.map_features:
		if lane.kind!="roads":continue
		var candidate:=PackedVector2Array()
		for q:Vector2 in lane.points:
			if not area.has_point(q):
				if candidate.size()>best.size():best=candidate
				candidate=PackedVector2Array()
				continue
			if candidate.is_empty() or q.distance_to(candidate[-1])>5.6:
				candidate.append(q)
		if candidate.size()>best.size():best=candidate
	return best

func run()->void:
	change_scene_to_file("res://scenes/island/unhinged.tscn")
	await scene_changed
	scene=current_scene
	scene.settings.sound=false
	scene.control.desktop=false
	scene.civilians.clock_rate=0.
	if is_instance_valid(scene.weather):scene.weather.preview(0,true)
	await frames(9)
	var land:Node3D=scene.island
	var car:=scene.fleet.cars[0] as SandboxVehicle
	var fails:=0
	var runs:Array=[["Viale Ovest, prima del vecchio giunto",Rect2(-328,-893,132,110)],
		["Viale centrale, dopo il vecchio giunto",Rect2(-177,-891,113,36)],["Viale Est",Rect2(-50,-893,282,93)]]
	if "--check-lido-legacy-seam" in OS.get_cmdline_user_args():
		runs=[["Viale Ovest, diagnostica giunto ereditato",Rect2(-328,-893,272,110)]]
	for plan in runs:
		var route:=road_segment(land,plan[1])
		if route.size()<8:
			print("ARRIVAL80 no legal roadway sample ",plan[0]," size=",route.size())
			fails+=1
			continue
		if route[0].x>route[-1].x:route.reverse()
		var result:=await drive(car,route,7.9)
		print("LIDO81_DRIVE_AREA ",plan[0]," points=",route.size()," success=",result)
		if not result:fails+=1
	print("LIDO81_DRIVE_RESULT failures=",fails)
	quit(fails)
