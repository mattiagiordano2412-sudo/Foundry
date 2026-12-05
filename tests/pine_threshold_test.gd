extends SceneTree
var failures:=0
var world:Node

func _initialize() -> void: run.call_deferred()
func expect(ok:bool,label:String) -> void:
	print(("PASS " if ok else "FAIL "),label)
	failures+=int(not ok)

func walk(route:PackedVector3Array) -> bool:
	world.hero.global_position=route[0]+Vector3.UP*.15
	world.hero.velocity=Vector3.ZERO
	var i:=1
	var stalled:=0
	for tick in 10500:
		if i>=route.size(): break
		var point:Vector3=world.hero.global_position
		var here:=Vector2(point.x,point.z)
		var aim:=Vector2(route[i].x,route[i].z)
		if here.distance_to(aim)<.48:
			i+=1
			continue
		var d:=here.direction_to(aim)
		var steer:=Vector3(d.x,0,d.y).rotated(Vector3.UP,-world.camera.yaw)
		world.control.stick=-Vector2(steer.x,steer.z)
		await physics_frame
		var motion:Vector3=world.hero.global_position-point
		stalled=stalled+1 if Vector2(motion.x,motion.z).length()<.006 else 0
		if stalled>150:
			print("Path stall ",world.hero.global_position," next ",route[i])
			for j in world.hero.get_slide_collision_count():
				var hit:KinematicCollision3D=world.hero.get_slide_collision(j)
				print(hit.get_collider().get_path()," / ",hit.get_normal())
			break
	world.control.stick=Vector2.ZERO
	return i>=route.size()


func run() -> void:
	change_scene_to_file("res://scenes/island/unhinged.tscn")
	await scene_changed
	world=current_scene
	world.settings.sound=false
	if is_instance_valid(world.civilians): world.civilians.clock_rate=0.0
	await physics_frame
	await physics_frame
	var node:Node3D=world.island.get_node_or_null("PineCreekThreshold")
	expect(is_instance_valid(node),"The Pine Creek threshold belongs to the single island")
	if not is_instance_valid(node):
		quit(failures)
		return
	var route:PackedVector3Array=node.get_meta("pine_footway")
	var ramp:PackedVector3Array=node.get_meta("station_ramp")
	var samples:PackedVector3Array=node.get_meta("pine_cement")
	var space:PhysicsDirectSpaceState3D=world.stage.get_world_3d().direct_space_state
	var audited:=0
	var bare:=0
	var bad:=0
	for i in range(1,route.size()):
		var length_value:=ceili(route[i-1].distance_to(route[i])/.5)
		for j in length_value+1:
			var p:=route[i-1].lerp(route[i],float(j)/float(length_value))
			var hit:=space.intersect_ray(PhysicsRayQueryParameters3D.create(p+Vector3.UP*.47,p-Vector3.UP*.25,1))
			audited+=1
			if hit.is_empty() or not node.is_ancestor_of(hit.collider) or absf(hit.position.y-p.y)>.07:
				bare+=1
			if world.island.is_road_lane(Vector2(p.x,p.z),.60):bad+=1
	expect(bare==0 and bad==0,"Continuous pavement outside traffic: %d / %d (%d road hits)" % [audited-bare,audited,bad])
	var covered:=0
	for p in samples:
		var hit:=space.intersect_ray(PhysicsRayQueryParameters3D.create(p+Vector3.UP*.38,p-Vector3.UP*.24,1))
		if not hit.is_empty() and node.is_ancestor_of(hit.collider) and absf(hit.position.y-p.y)<.06:
			covered+=1
		else:
			print("Concrete check misses ",p," ",hit.get("collider"))
	expect(covered==samples.size(),"Pavement by all three frontages: %d / %d" % [covered,samples.size()])
	expect(ramp[2].y-ramp[0].y>.27,"Station forecourt has a real, raised surface reached by a paved ramp")
	expect(await walk(route),"Player can walk south-to-north toward Pine Creek")
	route.reverse()
	expect(await walk(route),"Player can return north-to-south toward town")
	expect(await walk(ramp),"Player takes the station approach and returns to the sidewalk on foot")
	var pine_limit:Vector3=world.island.at(Vector2(193.7,274.6))
	var ground:=space.intersect_ray(PhysicsRayQueryParameters3D.create(pine_limit+Vector3.UP*.32,pine_limit-Vector3.UP*.22,1))
	expect(not ground.is_empty() and not node.is_ancestor_of(ground.collider),"The pine grove retains actual soil away from the parcel")
	expect(world.fleet.cars.size()==30,"Vehicle arrivals and parking remain intact")
	print("PINE_THRESHOLD_RESULT failures=",failures)
	unload_current_scene()
	await process_frame
	quit(failures)
