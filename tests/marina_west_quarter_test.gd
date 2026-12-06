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
	var west:=land.get_node_or_null("MarinaWestQuarter74") as Node3D
	expect(is_instance_valid(west),"new quarter is in the single live island")
	if not west:
		quit(failures)
		return
	var sites:Array=west.get_meta("west_plots74",[])
	var paths:Array=west.get_meta("west_routes74",[])
	var panels:=int(west.get_meta("west_panels74",0))
	var lamps:=int(west.get_meta("west_lamps74",0))
	var high:=0
	var building_solids:=0
	var max_dist:=0.0
	var space:PhysicsDirectSpaceState3D=world.stage.get_world_3d().direct_space_state
	for s:Dictionary in sites:
		var q:Vector2=s.location
		var p:Vector3=land.at(q)
		var hit:=space.intersect_ray(PhysicsRayQueryParameters3D.create(p+Vector3.UP*70.,p+Vector3.UP*.9,1))
		if not hit.is_empty() and west.is_ancestor_of(hit.collider): building_solids+=1
		high+=int(s.floors>=7)
		max_dist=maxf(max_dist,p.distance_to(land.at(sites[0].location)))
		print("WEST_PLOT ",q," floors=",s.floors)
	expect(sites.size()>=7 and high>=3 and max_dist>120. and building_solids==sites.size(),
		"waterfront quarter is playable geometry spanning %.1f m: %d plots, %d upper tiers, %d solid" % [max_dist,sites.size(),high,building_solids])
	expect(panels>=550 and paths.size()>=3 and lamps>=9 and world.day_night.light_pool.size()==4,
		"real ground connections and lamp fixtures in the mobile budget: %d panels, %d routes, %d lamps" % [panels,paths.size(),lamps])
	var front_length:=float(west.get_meta("west_new_front74",0.))
	expect(front_length>70.,"the established promenade was also widened through %.1f m of the neighborhood" % front_length)
	var walked:=0
	var metres:=0.
	var probes:=0
	var clearance:=0
	for route:PackedVector3Array in paths:
		if route.size()<3:continue
		for i in route.size():
			var p:=route[i]
			if i>0: metres+=p.distance_to(route[i-1])
			var ray:=PhysicsRayQueryParameters3D.create(p+Vector3.UP*.75,p-Vector3.UP*.44,1)
			var ground:=space.intersect_ray(ray)
			probes+=1
			if not ground.is_empty() and ground.position.y<p.y+.30 and not land.is_road_lane(Vector2(p.x,p.z),.14):
				clearance+=1
		if await walk(route):walked+=1
	expect(probes>=30 and clearance>=probes-1,"walkway connects with ground and avoids roads: %d/%d supports" % [clearance,probes])
	expect(walked==paths.size() and metres>36.,
		"normal controls walk every new access through the built blocks: %d/%d routes over %.1f m" % [walked,paths.size(),metres])
	print("WEST_QUAY74_RESULT failures=",failures)
	quit(failures)
