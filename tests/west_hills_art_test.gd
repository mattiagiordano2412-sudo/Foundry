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


func run() -> void:
	change_scene_to_file("res://scenes/island/unhinged.tscn")
	await scene_changed
	world=current_scene
	world.settings.sound=false
	if is_instance_valid(world.civilians): world.civilians.clock_rate=0.0
	await physics_frame
	await physics_frame
	var region:Node3D=world.island
	var space:=region.get_world_3d().direct_space_state
	var moved:Array=region.get_meta("marina_palm_clearance",[])
	expect(moved.size()==2,"Both trees recorded in the Marina facade incident have been relocated")
	var clashes:=0
	var bad_roots:=0
	var past_clashes:=0
	for palm:Dictionary in moved:
		var root:Vector3=palm.point
		var scale_value:float=palm.scale
		var footprint:Vector2=palm.old
		var old:Vector3=region.at(footprint)
		if not space.intersect_ray(PhysicsRayQueryParameters3D.create(old+Vector3.UP*18.,old+Vector3.UP*2.15,1)).is_empty():past_clashes+=1
		var root_hit:=space.intersect_ray(PhysicsRayQueryParameters3D.create(root+Vector3.UP*.11,root+Vector3.DOWN*.35,1))
		bad_roots+=int(root_hit.is_empty())
		for x in [-2.4,-1.2,0.,1.2,2.4]:
			for z in [-2.4,-1.2,0.,1.2,2.4]:
				var p:=root+Vector3(x,0,z)
				var hit:=space.intersect_ray(PhysicsRayQueryParameters3D.create(p+Vector3.UP*(scale_value*4.55+2.3),p+Vector3.UP*2.15,1))
				if not hit.is_empty():
					print("Tree envelope meets ",hit.get("collider").get_path()," at ",hit.get("position"))
					clashes+=1
	expect(past_clashes>=1 and clashes==0 and bad_roots==0,"Original palm location reproduced; moved crowns clear masonry and both roots sit in planted ground")
	var art:Node3D=region.get_node_or_null("SalitaDeiPini")
	expect(is_instance_valid(art),"Colline is the next playable scene on the same island")
	if not is_instance_valid(art):
		quit(failures)
		return
	var route:PackedVector3Array=art.get_meta("hill_walk")
	var houses:Array=art.get_meta("houses")
	var entries:Array=art.get_meta("house_entries")
	var min_h:=INF
	var max_h:=-INF
	var probe_issues:=0
	for i in range(1,route.size()):
		var first:=route[i-1]
		var last:=route[i]
		var p:=first.lerp(last,.5)
		var dy:=maxf(first.y,last.y)
		min_h=minf(min_h,dy)
		max_h=maxf(max_h,dy)
		var hit:=space.intersect_ray(PhysicsRayQueryParameters3D.create(p+Vector3.UP*1.35,p-Vector3.UP*.4,1))
		if hit.is_empty() or hit.position.y>p.y+.36 or region.is_road_lane(Vector2(p.x,p.z),.14):
			if probe_issues<8:print("Contour conflict ",p," hit ",hit.get("position"))
			probe_issues+=1
	expect(probe_issues==0 and max_h-min_h>4.5,"Retained contour walk changes ground level without blocking the road or crossing walls")
	expect(houses.size()>=3 and entries.size()>=3,"Distinct residences all attach to the downhill sidewalk with individual threshold approaches")
	for h:Dictionary in houses: print("House ",h.q," at ",h.altitude)
	expect(await walk(route),"Player can walk both curves of the hillside route")
	route.reverse()
	expect(await walk(route),"The uphill return is playable without jumping")
	var reached:=0
	for entry:PackedVector3Array in entries:
		if await walk(entry):
			entry.reverse()
			if await walk(entry): reached+=1
	expect(reached==entries.size() and reached>=3,"All new resident doorways can be reached from the sidewalk and left on foot: %d / %d" % [reached,entries.size()])
	expect(world.fleet.cars.size()==30,"Vehicle parking remains intact")
	print("HILLS_CAPE_RESULT failures=",failures)
	unload_current_scene()
	await process_frame
	quit(failures)
