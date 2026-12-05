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
	var node:Node3D=world.island.get_node_or_null("ValleEastFrontages")
	expect(is_instance_valid(node),"East frontage exists on unified island")
	if not is_instance_valid(node):
		quit(failures)
		return
	var route:PackedVector3Array=node.get_meta("east_route")
	var points:PackedVector3Array=node.get_meta("east_cement")
	var fronts:PackedVector2Array=node.get_meta("east_fronts")
	var space:PhysicsDirectSpaceState3D=world.stage.get_world_3d().direct_space_state
	var collars:=0
	for p in points:
		var hit:Dictionary=space.intersect_ray(PhysicsRayQueryParameters3D.create(p+Vector3.UP*.65,p-Vector3.UP*.102,1))
		var covered:bool=not hit.is_empty() and node.is_ancestor_of(hit.collider) and absf(hit.position.y-p.y)<.06
		collars+=int(covered)
		if not covered:print("Missing pavement at ",p," hit ",hit.get("position")," ",hit.get("collider"))
	expect(fronts.size()==2 and collars==24,"Concrete around all four new and retained buildings: %d / 24" % collars)
	var clips:=0
	for i in range(1,route.size()):
		var first:=route[i-1]
		var last:=route[i]
		var probes:=ceili(first.distance_to(last)/.5)
		for j in probes:
			var p:=first.lerp(last,float(j)/float(probes))
			var hit:Dictionary=space.intersect_ray(PhysicsRayQueryParameters3D.create(p+Vector3.UP*1.17,p-Vector3.UP*.26,1))
			if world.island.is_road_lane(Vector2(p.x,p.z),.14) or hit.is_empty() or hit.position.y>p.y+.26:
				if clips<5:print("Edge issue ",p," hit ",hit.get("position"))
				clips+=1
	expect(clips==0,"East sidewalk is continuous and never enters roadway")
	expect(await walk(route),"Player traverses Valle east toward the next block")
	route.reverse()
	expect(await walk(route),"Player returns by the same sidewalk")
	expect(world.fleet.cars.size()==30,"Vehicle arrivals and parking remain intact")
	print("VALLE_EAST_RESULT failures=",failures)
	unload_current_scene()
	await process_frame
	quit(failures)
