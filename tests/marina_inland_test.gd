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
	var group:Node3D=world.island.get_node_or_null("MarinaInland")
	expect(is_instance_valid(group),"Inland block pass is present on the main island")
	if not is_instance_valid(group):
		quit(failures)
		return
	var profiles:Array=group.get_meta("inland_profiles")
	var surface:Dictionary=group.get_meta("court_surface",{})
	expect(float(surface.get("rise",0.))>=.34 and int(surface.get("triangles",0))>=1000,
		"Library court contains real lower, middle and upper walking levels")
	var paved:=0
	for child:Node in group.get_children():
		if float(child.get_meta("walkable_front_m",0.))>=8.: paved+=1
	expect(paved>=6,"All six non-civic urban frontages have a continuous approach")
	var route:PackedVector3Array=group.get_meta("inland_walk")
	var floor_space:PhysicsDirectSpaceState3D=world.stage.get_world_3d().direct_space_state
	var solid_lots:=0
	var families:Dictionary={}
	for p:Dictionary in profiles:
		var q:Vector3=world.island.at(p.center)
		var hit:=floor_space.intersect_ray(PhysicsRayQueryParameters3D.create(q+Vector3.UP*92.,q+Vector3.UP*.1,1))
		solid_lots+=int(not hit.is_empty() and group.is_ancestor_of(hit.collider))
		print("Street front ",p.center," use ",p.family," floors ",p.floors)
		families[p.family]=true
	expect(profiles.size()>=6 and solid_lots==profiles.size() and families.size()==4,
		"Four distinct street uses and solid architecture on each accepted lot: %d / %d" % [solid_lots,profiles.size()])
	var issues:=0
	var probes:=0
	for i in range(1,route.size()):
		var first:=route[i-1]
		var last:=route[i]
		var side:=Vector3(first.z-last.z,0,last.x-first.x).normalized()
		for j in range(ceili(first.distance_to(last))):
			for offset in [-.48,0.,.48]:
				var p:Vector3=first.lerp(last,float(j)/float(ceili(first.distance_to(last))))+side*offset
				var hit:=floor_space.intersect_ray(PhysicsRayQueryParameters3D.create(p+Vector3.UP*1.15,p-Vector3.UP*.43,1))
				var lane:bool=world.island.is_road_lane(Vector2(p.x,p.z),.1)
				if hit.is_empty() or lane or hit.position.y>p.y+.24:
					if issues<8: print("Ground conflict ",p," lane ",lane," hit ",hit.get("position"))
					issues+=1
				probes+=1
	expect(issues==0,"Civic walk, all %d ground checks out of the vehicle lane (%d conflicts)" % [probes,issues])
	expect(await walk(route),"Player walks through library court")
	route.reverse()
	expect(await walk(route),"Player can traverse the civic walk in reverse")
	var colonnade:=PackedVector3Array([Vector3(1428.3,1.81,998.3),
		Vector3(1428.20,1.64,996.20),Vector3(1428.38,1.64,994.50),Vector3(1428.54,1.64,993.35)])
	expect(await walk(colonnade),"Player reaches the library door under the open colonnade")
	colonnade.reverse()
	expect(await walk(colonnade),"Player returns from the threshold to the square")
	expect(world.fleet.cars.size()==30,"Vehicle parking inventory remains 30")
	print("MARINA_INLAND_RESULT failures=",failures)
	unload_current_scene()
	await process_frame
	quit(failures)
