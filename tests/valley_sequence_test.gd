extends SceneTree
var world: Node
var failures := 0

func _initialize() -> void: run.call_deferred()
func expect(ok: bool,label:String) -> void:
	print(("PASS " if ok else "FAIL "),label)
	failures+=int(not ok)

func walk(trace: PackedVector2Array,max_ticks: int) -> bool:
	var a:=trace[0]
	world.hero.global_position=world.island.at(a)+Vector3.UP*.24
	world.hero.velocity=Vector3.ZERO
	var i:=1
	var stalled:=0
	for k in max_ticks:
		if i>=trace.size():
			break
		var goal:=trace[i]
		var point: Vector3=world.hero.global_position
		var delta:=Vector2(point.x,point.z).direction_to(goal)
		if Vector2(point.x,point.z).distance_to(goal)<.46:
			i+=1
			continue
		var steer:=Vector3(delta.x,0,delta.y).rotated(Vector3.UP,-world.camera.yaw)
		world.control.stick=-Vector2(steer.x,steer.z)
		await physics_frame
		var moved: Vector3=world.hero.global_position-point
		stalled=stalled+1 if Vector2(moved.x,moved.z).length()<.006 else 0
		if stalled>130 or world.hero.global_position.y<-2.37:
			break
	world.control.stick=Vector2.ZERO
	if i<trace.size():
		print("VALLEY_STALL ",world.hero.global_position," next ",trace[i])
		for j in world.hero.get_slide_collision_count():
			var hit: KinematicCollision3D=world.hero.get_slide_collision(j)
			print(hit.get_collider().get_path()," ",hit.get_normal())
	return i>=trace.size()


func path_length(line:PackedVector2Array) -> float:
	var value:=0.0
	for i in range(1,line.size()):
		value+=line[i-1].distance_to(line[i])
	return value


func run() -> void:
	change_scene_to_file("res://scenes/island/unhinged.tscn")
	await scene_changed
	world=current_scene
	world.settings.sound=false
	world.civilians.clock_rate=0.0
	await physics_frame
	await physics_frame
	var stretch:Node3D=world.island.get_node_or_null("ValleySequence")
	expect(is_instance_valid(stretch),"valley corridor is part of the one playable map")
	if not is_instance_valid(stretch):
		quit(failures)
		return
	var route:PackedVector2Array=stretch.get_meta("end_to_end")
	var roads:Array=stretch.get_meta("crossings")
	var building_count:int=stretch.get_meta("frontage")
	var dist:=path_length(route)
	expect(dist>800 and roads.size()>=2 and building_count>=7,"warehouse streets, river bridge and studio fronts: %.1f m, %s crossings, %s fronts" % [dist,roads.size(),building_count])
	var spatial:PhysicsDirectSpaceState3D=world.stage.get_world_3d().direct_space_state
	var bottomless:=0
	var high:=0
	var obstacles:=0
	for i in range(1,route.size()-1):
		var q:=route[i]
		var side:=route[i-1].direction_to(route[i+1]).orthogonal()
		for offset in [-.73,0.,.73]:
			var p:=q+side*float(offset)
			var origin:=Vector3(p.x,15.0,p.y)
			var cast:=PhysicsRayQueryParameters3D.create(origin,origin-Vector3.UP*18.6,1)
			var floor_hit:Dictionary=spatial.intersect_ray(cast)
			if floor_hit.is_empty():
				bottomless+=1
				continue
			var ground:Vector3=floor_hit.position
			if absf(p.y-698.0)<1.55 and p.x> -187 and p.x< -37:
				if ground.y>2.65:high+=1
				elif world.island.ground(p)<-1.6:bottomless+=1
			elif ground.y>float(world.island.ground(p))+3.55:
				print("VALLEY overhead/obstruction ",p," y=",ground.y," ",floor_hit.collider.get_path())
				obstacles+=1
	expect(high>=70 and bottomless==0 and obstacles==0,"supported clear walk between districts, including elevated existing canal deck")
	var links:Array=stretch.get_meta("walks")
	for i in links.size():
		var part:PackedVector2Array=links[i]
		expect(await walk(part,ceili(path_length(part)*43.0)),"player walks valley section %d with standard movement" % i)
	expect(await walk(route,ceili(dist*43.0)),"walk all the way from Deposito to Studi without reset")
	route.reverse()
	expect(await walk(route,ceili(dist*43.0)),"return from Studi to Deposito on the same supported route")
	expect(world.fleet.cars.size()==30,"parking inventory remains intact")
	print("VALLEY_RESULT failures=",failures)
	unload_current_scene()
	await process_frame
	quit(failures)
