extends SceneTree
var scene:Node
func _initialize()->void: run.call_deferred()
func frames(n:int)->void:
	for i in n:await physics_frame
func drive(car: SandboxVehicle,route: PackedVector2Array,speed: float) -> bool:
	var parking:=car.spawn_pose
	var a:=route[0]
	var direction:=a.direction_to(route[1])
	car.park_at(Vector3(a.x,scene.island.ground(a)+.21,a.y),atan2(direction.x,direction.y))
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
			print("BAY79_DRIVE_STOP ",p," goal ",goal," stopped ",stops)
			for i in car.get_slide_collision_count():
				var hit:=car.get_slide_collision(i)
				print("  collision ",hit.get_collider().get_path()," at ",hit.get_position())
			break
		await physics_frame
	scene.control.stick=Vector2.ZERO
	print("BAY79_DRIVE ",snappedf(length,.01),"m max_step=",snappedf(max_single,.001)," reached=",next>=route.size())
	scene.fleet.leave_to(scene.home)
	car.transform=parking
	car.spawn_pose=parking
	return next>=route.size() and max_single<.60


func run()->void:
	change_scene_to_file("res://scenes/island/unhinged.tscn")
	await scene_changed
	scene=current_scene
	scene.settings.sound=false
	scene.control.desktop=false
	scene.civilians.clock_rate=0.
	if is_instance_valid(scene.weather):scene.weather.preview(0,true)
	await frames(9)
	var route:=PackedVector2Array()
	var best:=0
	var land:Node3D=scene.island
	for lane in land.map_features:
		if lane.kind!="roads":continue
		var candidate:=PackedVector2Array()
		for q:Vector2 in lane.points:
			if 994.<q.x and q.x<1184. and 1120.<q.y and q.y<1166.:
				if candidate.is_empty() or q.distance_to(candidate[-1])>5.6:
					candidate.append(q)
		if candidate.size()>best:
			best=candidate.size()
			route=candidate
	if route.size()<20:
		printerr("No valid bay drive route")
		quit(1)
		return
	if route[0].x>route[-1].x:route.reverse()
	var car:=scene.fleet.cars[0] as SandboxVehicle
	var good:=await drive(car,route,9.3)
	print("BAY79_DRIVE_RESULT ok=",good," sampled road points=",route.size())
	quit(0 if good else 1)
