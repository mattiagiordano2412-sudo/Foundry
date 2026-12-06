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
	var total:=0
	var traverse_count:=0
	var space:PhysicsDirectSpaceState3D=world.stage.get_world_3d().direct_space_state
	for name in ["ValleExchange80","PortoExchange80"]:
		var district:=land.get_node_or_null(name) as Node3D
		expect(is_instance_valid(district),name+" is attached to the original island")
		if not district:continue
		var materialized:Dictionary=district.get_meta("arrival80",{})
		var sites:Array=materialized.get("sites",[])
		var paths:Array=materialized.get("paths",[])
		var shelter:PackedVector3Array=materialized.get("pavilions",PackedVector3Array())
		var probes:PackedVector3Array=materialized.get("probes",PackedVector3Array())
		var area:=float(materialized.get("area",0.))
		var registered:=0
		var safe:=0
		var n_walked:=0
		var n_supported:=0
		var ramp_nodes:=0
		var route_nodes:=0
		for row:Dictionary in sites:
			var point:Vector3=land.at(row.location)
			var hit:=space.intersect_ray(PhysicsRayQueryParameters3D.create(point+Vector3.UP*30.,point+Vector3.UP*.85,1))
			if not hit.is_empty() and district.is_ancestor_of(hit.collider):registered+=1
		for sample in probes:
			var hit:=space.intersect_ray(PhysicsRayQueryParameters3D.create(sample+Vector3.UP*.36,sample-Vector3.UP*.51,1))
			if not hit.is_empty() and hit.position.y<sample.y+.22 and not land.is_road_lane(Vector2(sample.x,sample.z),.14):safe+=1
			else:print("ARRIVAL80 occupied paving probe ",sample," collider=",hit.get("collider"))
		for route:PackedVector3Array in paths:
			var clear:=true
			for sample in route:
				var hit:=space.intersect_ray(PhysicsRayQueryParameters3D.create(sample+Vector3.UP*.68,sample-Vector3.UP*.69,1))
				route_nodes+=1
				if not hit.is_empty() and String(hit.collider.get_parent().name).begins_with("Walkable ramps"):ramp_nodes+=1
				if hit.is_empty() or hit.position.y>sample.y+.25 or land.is_road_lane(Vector2(sample.x,sample.z),.14):clear=false
			if clear:n_supported+=1
			if await walk(route):n_walked+=1
		expect(sites.size()>=2 and registered==sites.size() and int(materialized.get("frontage",0))>=7,
			"%s has real buildings, legible entrances and physical boundaries (%d/%d solid)." % [name,registered,sites.size()])
		expect(area>450. and probes.size()>20 and safe>=int(ceil(float(probes.size())*.95)),
			"%s paved foreground stays clear of the lane (%0.1f sqm; %d/%d support)." % [name,area,safe,probes.size()])
		expect(paths.size()>=1 and n_supported==paths.size() and n_walked==paths.size(),
			"%s access to individual addresses via usable walks (%d/%d)." % [name,n_walked,paths.size()])
		expect(route_nodes>0 and ramp_nodes>=int(float(route_nodes)*.68),"%s real ramp colliders bridge the earlier slabs (%d/%d terrain probes)." % [name,ramp_nodes,route_nodes])
		expect(shelter.size()>=1,"%s includes sheltered public stopping places aligned with its court." % name)
		total+=registered
		traverse_count+=n_walked
	expect(total>=4 and traverse_count>=3 and world.fleet.cars.size()==30,
		"both districts contribute connected ground floors without touching the fleet")
	print("ARRIVAL80_RESULT failures=",failures)
	quit(failures)
