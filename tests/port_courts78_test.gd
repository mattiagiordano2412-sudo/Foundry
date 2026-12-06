extends SceneTree
var failures:=0
var world:Node

func _initialize() -> void: run.call_deferred()
func expect(ok:bool,label:String) -> void:
	print(("PASS " if ok else "FAIL "),label)
	failures+=int(not ok)

func walk(route:PackedVector3Array) -> bool:
	world.hero.reset_at(route[0]+Vector3.UP*.1)
	world.hero.velocity=Vector3.ZERO
	var i:=1
	var stalled:=0
	for tick in 1540:
		if i>=route.size():break
		var point:Vector3=world.hero.global_position
		var q:=Vector2(point.x,point.z)
		var aim:=Vector2(route[i].x,route[i].z)
		if q.distance_to(aim)<.49:
			i+=1
			continue
		var d:=q.direction_to(aim)
		var steer:=Vector3(d.x,0,d.y).rotated(Vector3.UP,-world.camera.yaw)
		world.control.stick=-Vector2(steer.x,steer.z)
		await physics_frame
		var shift:Vector3=world.hero.global_position-point
		stalled=stalled+1 if Vector2(shift.x,shift.z).length()<.004 else 0
		if stalled>150:
			print("WEST_STALL ",point," next ",route[i])
			for j in world.hero.get_slide_collision_count():
				var hit:KinematicCollision3D=world.hero.get_slide_collision(j)
				print("  hit ",hit.get_collider().get_path())
			break
	world.control.stick=Vector2.ZERO
	return i==route.size()

func run() -> void:
	change_scene_to_file("res://scenes/island/unhinged.tscn")
	await scene_changed
	world=current_scene
	world.settings.sound=false
	world.control.desktop=false
	world.civilians.clock_rate=0.
	if is_instance_valid(world.weather): world.weather.preview(0,true)
	world.day_night.set_hour(21.25)
	await physics_frame
	await physics_frame
	var land:Node3D=world.island
	var courts:=land.get_node_or_null("PortCourts78") as Node3D
	expect(is_instance_valid(courts),"new public and service fronts extend the existing port")
	if not courts:
		quit(failures)
		return
	var sites:Array=courts.get_meta("port_courts78",[])
	expect(sites.size()>=2,"at least two real freight halls have checked terrain and links")
	var space:PhysicsDirectSpaceState3D=world.stage.get_world_3d().direct_space_state
	var built:=0
	var clear:=0
	var walked:=0
	for site:Dictionary in sites:
		var point:Vector3=land.at(site.center)
		var hit:=space.intersect_ray(PhysicsRayQueryParameters3D.create(point+Vector3.UP*30.,point+Vector3.UP*.8,1))
		built+=int(not hit.is_empty() and courts.is_ancestor_of(hit.collider))
		var route:=PackedVector3Array()
		for i in 12:
			var q:Vector2=(site.front as Vector2).lerp(site.walk,1.-float(i)/11.)
			var p:=land.at(q) as Vector3
			p.y+=.16
			route.append(p)
			var floor_hit:=space.intersect_ray(PhysicsRayQueryParameters3D.create(p+Vector3.UP*.55,p-Vector3.UP*.45,1))
			clear+=int(not floor_hit.is_empty() and floor_hit.position.y<p.y+.24 and not land.is_road_lane(q,.10))
		if await walk(route):walked+=1
	expect(built==sites.size(),"new storage halls use real collision geometry")
	expect(clear==12*sites.size() and walked==sites.size(),
		"all approaches connect to the playable quay and leave driving lanes clear: %s/%s" % [walked,sites.size()])
	print("PORT_COURTS78_RESULT failures=",failures)
	quit(failures)
