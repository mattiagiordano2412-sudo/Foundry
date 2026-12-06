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
	var district:Node3D=world.outskirts.town.district
	var seam:=district.get_node_or_null("RaccordoOvestHood")
	expect(is_instance_valid(seam),"The ordinary blocks continue beyond the original western Hood edge")
	if not is_instance_valid(seam):
		quit(failures)
		return
	expect(int(seam.get_meta("opened_west_faces",0))>0,"The original invisible west barrier was replaced only at the new planted passage")
	var route:=world_route(PackedVector3Array([Vector3(-19.15,.048,-33.0),Vector3(-19.15,.043,-34.24),
		Vector3(-19.16,.045,-35.28)]),district)
	route.append_array(world_route(seam.get_meta("spine"),district))
	var houses:Array=seam.get_meta("houses")
	var entries:Array=seam.get_meta("approaches")
	var types:Dictionary={}
	for h:Dictionary in houses: types[h.type]=true
	expect(houses.size()==14 and types.size()==4 and entries.size()==14,
		"The old street now steps through varied housing, checked door links and landscape")
	var rings:Array=seam.get_meta("concrete_collars",[])
	var surfaces:=0
	for child:Node in seam.get_children():
		if child.name.begins_with("Concrete apron on all four sides") and child is MeshInstance3D:
			surfaces+=int(child.mesh.get_surface_count()==1)
	var edge_points:=0
	for ring:PackedVector3Array in rings:
		edge_points+=ring.size()
	expect(surfaces==houses.size() and edge_points==houses.size()*4,
		"Concrete aprons form closed rings around the four sides of every house")
	var space:PhysicsDirectSpaceState3D=world.stage.get_world_3d().direct_space_state
	var clashes:=0
	var min_y:=INF
	var max_y:=-INF
	for i in range(1,route.size()):
		var p:=route[i-1].lerp(route[i],.5)
		var ray:=PhysicsRayQueryParameters3D.create(p+Vector3.UP*2.15,p-Vector3.UP*.47,1)
		var hit:Dictionary=space.intersect_ray(ray)
		min_y=minf(min_y,p.y)
		max_y=maxf(max_y,p.y)
		if hit.is_empty() or hit.position.y>p.y+.26:
			if clashes<10: print("Seam conflict ",district.to_local(p)," hit ",hit.get("position"))
			clashes+=1
	expect(clashes==0 and route[0].distance_to(route[-1])>134. and max_y-min_y>.15,
		"Continuous supported ground passing through more than one terrain level")
	expect(await walk(route),"Player can walk from campetto exit to the regional verge without jumping")
	route.reverse()
	expect(await walk(route),"The return to the original Hood is also physically playable")
	var ok_entries:=0
	for entry:PackedVector3Array in entries:
		if await walk(world_route(entry,district)):ok_entries+=1
	expect(ok_entries==entries.size(),"All residential thresholds reachable on foot: %d / %d" % [ok_entries,entries.size()])
	expect(world.fleet.cars.size()==30 and is_instance_valid(district.get_node_or_null("ViaDelCampo")),
		"Previous main street and vehicle inventory were preserved")
	print("HOOD_WEST_SEAM_RESULT failures=",failures)
	unload_current_scene()
	await process_frame
	quit(failures)
