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
	var dodge:=Vector2.INF
	var detours:=0
	var distance:=0.
	for j in range(1,route.size()):distance+=route[j].distance_to(route[j-1])
	for tick in maxi(1540,ceili(distance*63.)+420):
		if i>=route.size():break
		var point:Vector3=world.hero.global_position
		var q:=Vector2(point.x,point.z)
		var aim:=Vector2(route[i].x,route[i].z)
		if dodge.is_finite() and q.distance_to(dodge)<.37:
			dodge=Vector2.INF
		if not dodge.is_finite() and q.distance_to(aim)<.49:
			i+=1
			continue
		var d:=q.direction_to(dodge if dodge.is_finite() else aim)
		var steer:=Vector3(d.x,0,d.y).rotated(Vector3.UP,-world.camera.yaw)
		world.control.stick=-Vector2(steer.x,steer.z)
		await physics_frame
		var shift:Vector3=world.hero.global_position-point
		stalled=stalled+1 if Vector2(shift.x,shift.z).length()<.004 else 0
		if stalled==38 and detours<4:
			for j in world.hero.get_slide_collision_count():
				var hit:KinematicCollision3D=world.hero.get_slide_collision(j)
				if String(hit.get_collider().get_path()).contains("/CivilianPopulation/Civilian_"):
					var cross:=q.direction_to(aim).orthogonal()
					var side:float=1.0 if detours%2==0 else -1.0
					dodge=q+cross*side*1.52+q.direction_to(aim)*.54
					detours+=1
					stalled=0
					break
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
	if is_instance_valid(world.weather):world.weather.preview(0,true)
	world.day_night.set_hour(18.6)
	await physics_frame
	await physics_frame
	var land:Node3D=world.island
	var ward:=land.get_node_or_null("CivicCenter86")
	var square:=land.get_node_or_null("CivicSquareFinish")
	var link:=land.get_node_or_null("CivicMarketLink66")
	expect(is_instance_valid(ward) and is_instance_valid(square) and is_instance_valid(link),
		"new city edge is in original island with the fountain and pedestrian link")
	if not ward or not square or not link:
		quit(failures)
		return
	var spec:Dictionary=ward.get_meta("civic_86",{})
	var sites:Array=spec.get("plots",[])
	var space:PhysicsDirectSpaceState3D=world.stage.get_world_3d().direct_space_state
	var solid:=0
	var heights:Dictionary={}
	for p:Dictionary in sites:
		var q:Vector3=land.at(p.location)
		var hit:=space.intersect_ray(PhysicsRayQueryParameters3D.create(q+Vector3.UP*115.,q+Vector3.UP*.54,1))
		solid+=int(not hit.is_empty() and ward.is_ancestor_of(hit.collider))
		heights[int(p.floors)]=true
	expect(sites.size()>=12 and solid==sites.size() and heights.size()>=5,
		"%d/%d actual occupied civic blocks, %d heights" % [solid,sites.size(),heights.size()])
	expect(int(spec.get("west",0))>=2 and int(spec.get("north",0))>=2 and int(spec.get("market",0))>=2,
		"fronts continue through west, north and market rather than a single corner")
	expect(int(spec.get("volumes",0))>=32 and int(spec.get("shops",0))>=45 and float(spec.get("area",0.))>=1200.,
		"actual building layers, street fronts and civic sidewalk landings")
	var passed:=0
	var total:=0
	for route:PackedVector3Array in spec.get("paths",[]):
		for ix in range(0,route.size()-1,17):
			var chunk:=route.slice(ix,mini(route.size(),ix+18))
			if chunk.size()<2:continue
			total+=1
			if await walk(chunk):passed+=1
	expect(total>=5 and passed==total,"%d/%d player-controller walks arrive at thresholds" % [passed,total])
	var civic:PackedVector3Array=link.get_meta("civic_link_route",[])
	expect(civic.size()>5 and await walk(civic),"original fountain-to-market path still works")
	var entries:PackedVector3Array=spec.get("lot_entries",PackedVector3Array())
	var access:=0
	for q in entries:
		var under:=space.intersect_ray(PhysicsRayQueryParameters3D.create(q+Vector3.UP*.57,q-Vector3.UP*.87,1))
		var over:=space.intersect_ray(PhysicsRayQueryParameters3D.create(q+Vector3.UP*.58,q+Vector3.UP*2.15,1))
		if not under.is_empty() and over.is_empty() and not land.is_road_lane(Vector2(q.x,q.z),.14):access+=1
	expect(entries.size()>=2 and access==entries.size() and float(spec.get("public_floor",0.))>=58.,
		"readable civic plaza rooms without blocking the floor (%d/%d approaches, %.1f sq m)" %
		[access,entries.size(),spec.get("public_floor",0.)])
	var plaza:float=spec.get("central_floor",0.)
	var gardens:int=spec.get("gardens",0)
	expect(plaza>=1300. and gardens>=3,
		"the central square uses a connected floor and several edge planting rooms (%d gardens, %.1f sq m)" % [gardens,plaza])
	print("CIVIC88_RESULT failures=",failures)
	quit(failures)
