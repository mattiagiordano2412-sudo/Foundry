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


func run()->void:
	change_scene_to_file("res://scenes/island/unhinged.tscn")
	await scene_changed
	world=current_scene
	world.settings.sound=false
	if is_instance_valid(world.civilians):world.civilians.clock_rate=0.
	await physics_frame
	await physics_frame
	var node:Node3D=world.island.get_node_or_null("BoroughMarketLanes")
	expect(is_instance_valid(node),"Borough lanes are part of the unified map")
	if not is_instance_valid(node):
		quit(failures)
		return
	var blocks:Node3D=world.island.get_node_or_null("BoroughMarketBlocks")
	var route:PackedVector3Array=node.get_meta("borough_lane")
	var ramp:PackedVector3Array=node.get_meta("borough_ramp")
	var store:PackedVector3Array=node.get_meta("borough_store")
	var samples:PackedVector3Array=node.get_meta("borough_cement")
	var space:PhysicsDirectSpaceState3D=world.stage.get_world_3d().direct_space_state
	var audited:=0
	var bare:=0
	var road:=0
	for trace:PackedVector3Array in [route,ramp,store]:
		for i in range(1,trace.size()):
			var n:=ceili(trace[i-1].distance_to(trace[i])/.45)
			for j in n+1:
				var p:=trace[i-1].lerp(trace[i],float(j)/float(n))
				var query:=PhysicsRayQueryParameters3D.create(p+Vector3.UP*.43,p-Vector3.UP*.26,1)
				var hit:=space.intersect_ray(query)
				audited+=1
				var old_pave:bool=not hit.is_empty() and node.is_ancestor_of(hit.collider) and absf(hit.position.y-p.y)<=.07
				# The new joined edge can intentionally cover the original slab;
				# allow only these named paving meshes near the old elevation.
				var joined_pave:bool=not hit.is_empty() and is_instance_valid(blocks) and blocks.is_ancestor_of(hit.collider) and absf(hit.position.y-p.y)<=.17 and (String(hit.collider.name).begins_with("Borough lanes") or String(hit.collider.name).begins_with("Concrete collars"))
				if not old_pave and not joined_pave:
					bare+=1
					if bare<10: print("Uncovered ",p," ",hit)
				if world.island.is_road_lane(Vector2(p.x,p.z),.39):road+=1
	expect(bare==0 and road==0,"Continuous walkable finish and no roadway overlap: %d / %d (%d road hits)" % [audited-bare,audited,road])
	var paved:=0
	for p in samples:
		var hit:=space.intersect_ray(PhysicsRayQueryParameters3D.create(p+Vector3.UP*.24,p-Vector3.UP*.13,1))
		if not hit.is_empty() and node.is_ancestor_of(hit.collider) and absf(hit.position.y-p.y)<.06:
			paved+=1
		else:
			# Some veranda treads are part of the existing concrete access;
			# probe the new slab underneath without destroying the treads.
			var query:=PhysicsRayQueryParameters3D.create(p+Vector3.UP*.058,p-Vector3.UP*.06,1)
			hit=space.intersect_ray(query)
			if not hit.is_empty() and node.is_ancestor_of(hit.collider) and absf(hit.position.y-p.y)<.06:
				paved+=1
			else:
				print("Paving check misses ",p," ",hit.get("collider"))
	expect(samples.size()==36 and paved==36,"Concrete physically surrounds all three existing buildings: %d / 36" % paved)
	expect(ramp[-1].y-ramp[0].y>.33,"The court is at a real, accessible higher grade")
	expect(await walk(route),"Player walks from the existing market into the residential lane")
	route.reverse()
	expect(await walk(route),"Player returns to the market")
	expect(await walk(ramp),"Player climbs the side ramp up to the court")
	ramp.reverse()
	expect(await walk(ramp),"Player can walk down to the lane")
	expect(await walk(store),"Player reaches the existing kiosk threshold from the lane")
	expect(world.fleet.cars.size()==30,"Vehicle arrivals and parking remain intact")
	print("BOROUGH_LANES_RESULT failures=",failures)
	unload_current_scene()
	await process_frame
	quit(failures)
