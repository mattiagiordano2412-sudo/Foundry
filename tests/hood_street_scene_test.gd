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
	for tick in 3200:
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


func world_route(local:PackedVector3Array,district:Node3D) -> PackedVector3Array:
	var result:=PackedVector3Array()
	for p in local:result.append(district.to_global(p))
	return result

func run() -> void:
	change_scene_to_file("res://scenes/island/unhinged.tscn")
	await scene_changed
	world=current_scene
	world.settings.sound=false
	if is_instance_valid(world.civilians): world.civilians.clock_rate=0.0
	await physics_frame
	await physics_frame
	var district:Node3D=world.outskirts.town.district
	var hood:=district.get_node_or_null("ViaDelleBotteghe")
	expect(is_instance_valid(hood),"The Hood improved within the same playable island")
	if not is_instance_valid(hood):
		quit(failures)
		return
	var route:PackedVector3Array=world_route(hood.get_meta("hood_route"),district)
	var entrances:Array=hood.get_meta("hood_thresholds")
	var blockers:=0
	var space:PhysicsDirectSpaceState3D=world.stage.get_world_3d().direct_space_state
	for i in range(1,route.size()):
		var first:=route[i-1]
		var last:=route[i]
		var count:=ceili(first.distance_to(last)/.43)
		for j in count:
			var p:=first.lerp(last,float(j)/float(count))
			var road:bool=world.island.is_road_lane(Vector2(p.x,p.z),.14)
			var hit:Dictionary=space.intersect_ray(PhysicsRayQueryParameters3D.create(p+Vector3.UP*1.14,p-Vector3.UP*.43,1))
			if road or hit.is_empty() or hit.position.y>p.y+.30:
				if blockers<10: print("Lane or ground ",p," local ",district.to_local(p)," hit ",hit.get("position")," road ",road)
				blockers+=1
	expect(blockers==0,"Public connection is supported and outside the car lanes")
	expect(await walk(route),"Player can walk market gate to repair gate")
	route.reverse()
	expect(await walk(route),"Player can walk repair gate back to market")
	var arrived:=0
	for entry:PackedVector3Array in entrances:
		var line:=world_route(entry,district)
		if await walk(line):
			line.reverse()
			if await walk(line): arrived+=1
	expect(arrived==3,"All new street thresholds reached and exited in the playable scene: %d / 3" % arrived)
	expect(is_instance_valid(district.get_node_or_null("CountyHood_District_Atelier")) and world.fleet.cars.size()==30,
		"Original market and repair row preserved, together with all 30 parking positions")
	print("HOOD_STREET_RESULT failures=",failures)
	unload_current_scene()
	await process_frame
	quit(failures)
