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
	world.civilians.process_mode=Node.PROCESS_MODE_DISABLED
	for actor:CollisionObject3D in world.civilians.find_children("*","CollisionObject3D",true,false):
		actor.collision_layer=0
		actor.collision_mask=0
	await physics_frame
	await physics_frame
	var land:Node3D=world.island
	var node:=land.get_node_or_null("ValleRoadJoin68")
	expect(is_instance_valid(node),"Valle approach built in the unified island")
	if node==null:
		quit(failures)
		return
	var route:PackedVector3Array=node.get_meta("valle_approach_route")
	var probes:PackedVector3Array=node.get_meta("valle_approach_surface")
	var facepoints:PackedVector3Array=node.get_meta("valle_approach_facade")
	var normal:Vector3=node.get_meta("valle_approach_normal")
	var sp:=land.get_world_3d().direct_space_state
	var walked:=0
	var concrete:=0
	var wall:=0
	for p in probes:
		var hit:=sp.intersect_ray(PhysicsRayQueryParameters3D.create(land.to_global(p+Vector3.UP*.62),land.to_global(p-Vector3.UP*.32),1))
		if not hit.is_empty() and node.is_ancestor_of(hit.collider):concrete+=1
	for p in route:
		var hit:=sp.intersect_ray(PhysicsRayQueryParameters3D.create(p+Vector3.UP*1.3,p-Vector3.UP*.40,1))
		if not hit.is_empty() and hit.position.y<p.y+.29 and not land.is_road_lane(Vector2(p.x,p.z),.16):walked+=1
	for p in facepoints:
		var hit:=sp.intersect_ray(PhysicsRayQueryParameters3D.create(p+normal*.91,p-normal*.59,1))
		if not hit.is_empty() and hit.normal.dot(normal)>.92:wall+=1
	expect(walked==route.size(),"walk never enters road or gains a standing obstruction: %d/%d" % [walked,route.size()])
	expect(concrete>=probes.size()-2,"the new walkway has terrain-matched physical paving: %d/%d" % [concrete,probes.size()])
	expect(wall==4,"warehouse trim attaches to an existing wall: %d/4" % wall)
	var paving_count:int=node.get_meta("valle_approach_cells",0)
	var court:int=node.get_meta("valle_approach_yard",0)
	expect(paving_count>900 and court>=650,"the apron links the warehouse to the continuous walk")
	var east:Node3D=land.get_node("ValleEastFrontages")
	var old_route:PackedVector3Array=east.get_meta("east_route")
	for i in range(5,13):
		route.append(land.to_global(old_route[i]))
	expect(await walk(route),"normal controls reach the existing clinic court from the start of the new walk")
	route.reverse()
	expect(await walk(route),"normal controls return all the way to the fork")
	expect(world.fleet.cars.size()==30,"vehicle roster unchanged")
	print("VALLE_JOIN68 frame_points=",walked," pavement=",paving_count," yard=",court," face=",wall," failures=",failures)
	quit(failures)
