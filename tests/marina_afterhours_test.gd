extends SceneTree
var failures:=0
var world:Node
var occupied:=0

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
		if tick%22==0 and world.civilians.active.size()>0:occupied+=1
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
	world.day_night.set_hour(20.72)
	await physics_frame
	await physics_frame
	var node:Node3D=world.island.get_node_or_null("MarinaCordai")
	expect(is_instance_valid(node) and int(node.get_meta("cordai_built",0))==3,"The streets and three separate fronts belong to the existing Marina")
	if failures>0:
		quit(failures)
		return
	var coast:Node3D=world.island.get_node_or_null("ConnectedMarina")
	expect(is_instance_valid(coast),"Evening market is in the existing connected city")
	var luminous:=coast.find_children("OccupiedInterior*", "MultiMeshInstance3D", true, false)
	var panels:=0
	for batch in luminous:
		panels+=batch.multimesh.instance_count
		expect(batch.material_override.shader.resource_path.ends_with("marina_afterhours.gdshader"),"Marina luminous panels use the day/night shader")
	expect(panels>=25,"Lit shopfronts and market counters, %d batched panels" % panels)
	var registered_lamps:=0
	for q:Vector3 in world.island.day_night_lamp_points:
		if Vector2(q.x,q.z).distance_to(Vector2(1309,1151.25))<13:
			registered_lamps+=1
	expect(registered_lamps>=3,"Market registers both counter aisles with the existing mobile light pool")
	var widespread:int=world.island.get_meta("urban_contact_buildings",0)
	var collared_meshes:Array[Node]=world.island.find_children("UrbanContact_*","MeshInstance3D",true,false)
	expect(widespread>250 and collared_meshes.size()>15,"Cement begins at the wall on repeated urban bases beyond Marina: %d buildings / %d batches" % [widespread,collared_meshes.size()])
	var route:PackedVector3Array=node.get_meta("cordai_through")
	var hall:PackedVector3Array=node.get_meta("cordai_hall")
	var east:PackedVector3Array=node.get_meta("cordai_east")
	var samples:PackedVector3Array=node.get_meta("cordai_collars")
	var space:PhysicsDirectSpaceState3D=world.stage.get_world_3d().direct_space_state
	var legal:=0
	var checked:=0
	for trace:PackedVector3Array in [route,hall,east]:
		for i in range(1,trace.size()):
			var n:=ceili(trace[i-1].distance_to(trace[i])/.57)
			for j in n+1:
				var p:=trace[i-1].lerp(trace[i],float(j)/float(n))
				var query:=PhysicsRayQueryParameters3D.create(p+Vector3.UP*.43,p-Vector3.UP*.21,1)
				var hit:=space.intersect_ray(query)
				checked+=1
				var ok:bool=not hit.is_empty() and hit.position.y>p.y-.09 and not world.island.is_road_lane(Vector2(p.x,p.z),.39)
				if ok:legal+=1
				elif checked-legal<=6:print("Missing pavement along the connector ",p," ",hit)
	expect(legal==checked,"Ground continuity and no road overlap across the old boundaries: %d / %d" % [legal,checked])
	var covered:=0
	for p in samples:
		var hit:=space.intersect_ray(PhysicsRayQueryParameters3D.create(p+Vector3.UP*.26,p-Vector3.UP*.13,1))
		if not hit.is_empty() and node.is_ancestor_of(hit.collider) and absf(hit.position.y-p.y)<.075:
			covered+=1
		else:
			print("Concrete check misses ",p," ",hit.get("collider"))
	expect(covered==36 and samples.size()==36,"Hardscape reaches all four sides of three new fronts: %d / 36" % covered)
	expect(hall[-1].y-hall[0].y>.19 and east[-1].y-east[0].y>.16,"Two real grade transitions toward the working thresholds")
	expect(await walk(route),"Uninterrupted normal-camera walk from the garden to the original boat terrace")
	route.reverse()
	expect(await walk(route),"Player can return, with the resident simulation still active")
	expect(await walk(hall),"Player walks into the cordmakers' open bay, not just against a façade")
	hall.reverse()
	expect(await walk(hall),"Player can exit the bay without climbing or jumping")
	expect(await walk(east),"Player can go up the sailmaker ramp without jumping")
	expect(occupied>0 and world.civilians.clock_rate>0.,"Resident simulation active during the routes (%d occupied samples)" % occupied)
	expect(world.fleet.cars.size()==30,"Vehicle arrivals and parking remain intact")
	print("MARINA_AFTERHOURS_RESULT failures=",failures)
	unload_current_scene()
	await process_frame
	quit(failures)
