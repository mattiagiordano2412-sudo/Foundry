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
	var report:Dictionary=land.get_meta("connected_blocks78",{})
	var routes:Array=land.get_meta("connected_routes78",[])
	var active_areas:=0
	var built:=0
	for name in report:
		active_areas+=int(int(report[name])>0)
		built+=int(report[name])
	expect(active_areas>=4 and built>=17 and routes.size()==built,
		"actual connected buildings across the map: %d plots, %d populated areas" % [built,active_areas])
	var samples:=0
	var fails:=0
	var solid:=0
	var traversed:=0
	var tried:Dictionary={}
	var space:PhysicsDirectSpaceState3D=world.stage.get_world_3d().direct_space_state
	for r:Dictionary in routes:
		var c:Vector3=r.center
		var b:Vector2=r.curb
		var e:Vector2=r.entry
		var hit:=space.intersect_ray(PhysicsRayQueryParameters3D.create(c+Vector3.UP*45.,c+Vector3.UP*.65,1))
		solid+=int(not hit.is_empty() and hit.position.y>c.y+.64)
		var walk_points:=PackedVector3Array()
		for i in 7:
			var q:=b.lerp(e,float(i)/6.)
			var p:=Vector3(q.x,float(land.ground(q))+.17,q.y)
			var ground:=space.intersect_ray(PhysicsRayQueryParameters3D.create(p+Vector3.UP*.50,p-Vector3.UP*.63,1))
			samples+=1
			fails+=int(ground.is_empty() or land.is_road_lane(q,.13))
			if i==0 or i in [2,4,5]:walk_points.append(p)
		if not tried.has(r.name):
			tried[r.name]=true
			var result:=await walk(walk_points)
			traversed+=int(result)
			print("TRAVERSE ",r.name," ",result)
	expect(built>0 and solid==built,"every added building has a real floor and volume: %d/%d" % [solid,built])
	expect(samples>0 and fails==0,"grounds and open road shoulders: %d/%d" % [samples-fails,samples])
	expect(traversed>=4 and tried.size()==traversed,"walk the new paved access in each tested district: %d/%d" % [traversed,tried.size()])
	print("CONNECTED_BLOCKS78_RESULT failures=",failures)
	quit(failures)
