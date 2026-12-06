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
	var distance:=0.
	for j in range(1,route.size()):distance+=route[j].distance_to(route[j-1])
	for tick in maxi(1540,ceili(distance*63.)+420):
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
	var ward:=land.get_node_or_null("MarinaPromenade79") as Node3D
	expect(is_instance_valid(ward),"bay extension shares the original playable island")
	if not ward:
		quit(failures)
		return
	var sites:Array=ward.get_meta("bay_courts79",[])
	var paths:Array=ward.get_meta("bay_routes79",[])
	var tiles:=int(ward.get_meta("bay_tiles79",0))
	var metres:=float(ward.get_meta("bay_metres79",0.))
	var types:Dictionary={}
	var grounded:=0
	var space:PhysicsDirectSpaceState3D=world.stage.get_world_3d().direct_space_state
	for s:Dictionary in sites:
		var q:Vector2=s.location
		var point:Vector3=land.at(q)
		var hit:=space.intersect_ray(PhysicsRayQueryParameters3D.create(point+Vector3.UP*70.,point+Vector3.UP*.9,1))
		if not hit.is_empty() and ward.is_ancestor_of(hit.collider): grounded+=1
		types[int(s.floors)]=true
	expect(sites.size()>=8 and types.size()>=4 and grounded==sites.size(),
		"distinct and real stepped profiles: %d / %d buildings / %d heights" % [grounded,sites.size(),types.size()])
	expect(tiles>=1800 and paths.size()>=6 and metres>145.,
		"public forecourts and path connections: %d tiles and %d linked thresholds (%0.1f m)" % [tiles,paths.size(),metres])
	expect(int(ward.get_meta("bay_volumes79",0))>18 and int(ward.get_meta("bay_fronts79",0))>35,
		"several distinct collidable volumes and articulated ground-floor bays")
	var walked:=0
	var probe:=0
	var support:=0
	for route:PackedVector3Array in paths:
		if route.size()<2:continue
		for point in route:
			var hit:=space.intersect_ray(PhysicsRayQueryParameters3D.create(point+Vector3.UP*.65,point-Vector3.UP*.72,1))
			support+=int(not hit.is_empty() and hit.position.y<point.y+.28 and not land.is_road_lane(Vector2(point.x,point.z),.14))
			probe+=1
		var done:=await walk(route)
		if not done: print("BAY79 threshold not reached ",route[0]," -> ",route[-1]," size=",route.size())
		if done:walked+=1
	expect(probe>=59 and support==probe,"every connection is supported and stays off active lanes: %d/%d" % [support,probe])
	expect(walked==paths.size() and walked>=6,"normal controls traverse each new threshold: %d/%d" % [walked,paths.size()])
	var shore:PackedVector3Array=ward.get_meta("bay_greenway79",PackedVector3Array())
	var green_dist:=0.
	var misses:=0
	for i in shore.size():
		var p:=shore[i]
		var hit:=space.intersect_ray(PhysicsRayQueryParameters3D.create(p+Vector3.UP*.68,p-Vector3.UP*.76,1))
		misses+=int(hit.is_empty() or hit.position.y>p.y+.30 or land.is_road_lane(Vector2(p.x,p.z),.44))
		if i>0:green_dist+=p.distance_to(shore[i-1])
	var expected_length:=float(ward.get_meta("bay_green_length79",0.))
	var ed:=int(ward.get_meta("bay_edges79",0))
	expect(shore.size()>=50 and green_dist>145. and expected_length>green_dist*.91 and misses==0 and ed>=8,
		"shore route connects both existing walks, without an unpaved gap: %.1f/%.1f m, %d misses, %d edge gardens" % [expected_length,green_dist,misses,ed])
	var route_shore_count:=0
	var route_shore_passed:=0
	for i in range(0,shore.size()-1,16):
		var route:=shore.slice(i,mini(i+17,shore.size()))
		if route.size()<2:continue
		route_shore_count+=1
		var done:=await walk(route)
		if not done: print("BAY79 greenway segment not reached ",route[0]," -> ",route[-1]," size=",route.size())
		if done:route_shore_passed+=1
	expect(route_shore_count>=4 and route_shore_passed==route_shore_count,
		"entire coast can be walked by chaining playable segments: %d/%d" % [route_shore_passed,route_shore_count])
	var plazas:PackedVector3Array=ward.get_meta("bay_square_probes79",PackedVector3Array())
	var area:=float(ward.get_meta("bay_square_area79",0.))
	var safe:=0
	for p in plazas:
		var under:=space.intersect_ray(PhysicsRayQueryParameters3D.create(p+Vector3.UP*.50,p-Vector3.UP*.65,1))
		safe+=int(not under.is_empty() and under.position.y<p.y+.24 and not land.is_road_lane(Vector2(p.x,p.z),.14))
	expect(area>=1600. and plazas.size()>25 and safe==plazas.size(),
		"four forecourt locations are joined to physical ground (%0.1f square m, %d/%d supports)" % [area,safe,plazas.size()])
	print("BAY79_RESULT failures=",failures)
	quit(failures)
