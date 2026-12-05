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
	var node:Node3D=world.island.get_node_or_null("DepotFrontages")
	expect(is_instance_valid(node),"Same island, connected working sheds")
	if not is_instance_valid(node):
		quit(failures)
		return
	var route:PackedVector3Array=node.get_meta("depot_route")
	var points:PackedVector3Array=node.get_meta("depot_floor")
	var space:PhysicsDirectSpaceState3D=world.stage.get_world_3d().direct_space_state
	var collars:=0
	for p in points:
		var hit:Dictionary=space.intersect_ray(PhysicsRayQueryParameters3D.create(p+Vector3.UP*.69,p-Vector3.UP*.078,1))
		var covered:bool=not hit.is_empty() and node.is_ancestor_of(hit.collider) and absf(hit.position.y-p.y)<.06
		collars+=int(covered)
		if not covered:print("Missing pavement at ",p," hit ",hit.get("position")," ",hit.get("collider"))
	expect(collars==12,"Physical concrete at all four sides of three sheds: %d / 12" % collars)
	var duplicates:=0
	for entry:Dictionary in world.island.inventory:
		if entry.name!="Capannone del deposito":continue
		if float(entry.position.x)>-590. and float(entry.position.x)<-532. and absf(float(entry.position.z)-544.)<3.:
			duplicates+=1
	expect(duplicates==0,"No duplicate shells over the two retained industrial buildings")
	var crossings:=0
	var clips:=0
	for i in range(1,route.size()):
		var first:=route[i-1]
		var last:=route[i]
		var probes:=ceili(first.distance_to(last)/.5)
		for j in probes:
			var p:=first.lerp(last,float(j)/float(probes))
			var in_road:bool=world.island.is_road_lane(Vector2(p.x,p.z),-.36)
			var hit:Dictionary=space.intersect_ray(PhysicsRayQueryParameters3D.create(p+Vector3.UP*1.17,p-Vector3.UP*.34,1))
			if in_road:crossings+=1
			if hit.is_empty() or hit.position.y>p.y+.26 or (in_road and node.is_ancestor_of(hit.collider)):
				if clips<5:print("Route obstruction ",p," ",hit.get("position")," ",hit.get("collider"))
				clips+=1
	expect(clips==0 and crossings>10,"Pavement connects via a flush crossing without blocking the road")
	expect(await walk(route),"Player traverses the sheds to the existing Studios connector")
	route.reverse()
	expect(await walk(route),"Player returns to the west yard on the same route")
	expect(world.fleet.cars.size()==30,"Vehicle arrivals and parking remain intact")
	var mensa:PackedVector3Array=node.get_meta("mensa_walk")
	var around_mensa:PackedVector3Array=node.get_meta("mensa_cement")
	var covered_mensa:=0
	var max_lift:=0.
	for p in around_mensa:
		var hit:Dictionary=space.intersect_ray(PhysicsRayQueryParameters3D.create(p+Vector3.UP*.60,p-Vector3.UP*.08,1))
		if not hit.is_empty() and node.is_ancestor_of(hit.collider) and absf(hit.position.y-p.y)<.06:
			covered_mensa+=1
		else: print("Canteen apron at ",p," hit ",hit.get("position")," ",hit.get("collider"))
	for p in mensa:
		var point:Vector3=world.island.at(Vector2(p.x,p.z))
		max_lift=maxf(max_lift,p.y-point.y)
	expect(covered_mensa==4,"Canteen has a continuous concrete perimeter, %d / 4" % covered_mensa)
	expect(max_lift>=.22,"Terrace is physically raised by a walkable approach")
	expect(await walk(mensa),"Player can walk from the main sidewalk up to the canteen")
	mensa.reverse()
	expect(await walk(mensa),"Player can return to the main sidewalk from the canteen")
	print("DEPOT_FRONTAGES_RESULT failures=",failures)
	unload_current_scene()
	await process_frame
	quit(failures)
