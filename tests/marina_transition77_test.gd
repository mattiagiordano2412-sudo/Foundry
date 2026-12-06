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
	var ward:=land.get_node_or_null("MarinaTransition77") as Node3D
	expect(is_instance_valid(ward),"west boundary is part of the original island")
	if not ward:
		quit(failures)
		return
	var sites:Array=ward.get_meta("transition_plots77",[])
	var paths:Array=ward.get_meta("transition_routes77",[])
	var tiles:=int(ward.get_meta("transition_tiles77",0))
	var metres:=float(ward.get_meta("transition_metres77",0.))
	var types:Dictionary={}
	var grounded:=0
	var space:PhysicsDirectSpaceState3D=world.stage.get_world_3d().direct_space_state
	for s:Dictionary in sites:
		var q:Vector2=s.location
		var point:Vector3=land.at(q)
		var hit:=space.intersect_ray(PhysicsRayQueryParameters3D.create(point+Vector3.UP*70.,point+Vector3.UP*.9,1))
		if not hit.is_empty() and ward.is_ancestor_of(hit.collider): grounded+=1
		types[int(s.floors)]=true
	expect(sites.size()>=4 and types.size()>=3 and grounded==sites.size(),
		"distinct and real building footprints at the edge: %d / %d buildings / %d heights" % [grounded,sites.size(),types.size()])
	expect(tiles>=180 and paths.size()>=2 and metres>20.,
		"measurable paved courts and routes: %d tiles and %d links (%0.1f m)" % [tiles,paths.size(),metres])
	var walked:=0
	var probe:=0
	var support:=0
	for route:PackedVector3Array in paths:
		if route.size()<2:continue
		for point in route:
			var hit:=space.intersect_ray(PhysicsRayQueryParameters3D.create(point+Vector3.UP*.65,point-Vector3.UP*.72,1))
			support+=int(not hit.is_empty() and hit.position.y<point.y+.28 and not land.is_road_lane(Vector2(point.x,point.z),.14))
			probe+=1
		if await walk(route):walked+=1
	expect(probe>=10 and support==probe,"every connection is supported and stays off active lanes: %d/%d" % [support,probe])
	expect(walked==paths.size() and walked>=2,"normal controls traverse the perimeter into existing paths: %d/%d" % [walked,paths.size()])
	print("MARINA_TRANSITION77_RESULT failures=",failures)
	quit(failures)
