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
	if is_instance_valid(world.weather): world.weather.preview(0,true)
	world.day_night.set_hour(18.6)
	await physics_frame
	await physics_frame
	var land:Node3D=world.island
	var ward:=land.get_node_or_null("MarinaBasin82") as Node3D
	var harbor:=land.get_node_or_null("MarinaArtEdge") as Node3D
	expect(is_instance_valid(ward) and is_instance_valid(harbor),"one unified map retains original harbor and rebuilt inland frontage")
	if not ward or not harbor:
		quit(failures)
		return
	var data:Dictionary=ward.get_meta("marina_basin82",{})
	var sites:Array=data.get("plots",[])
	var historic:Array=harbor.get_meta("harbor_refitted82",[])
	var inland:Node3D=land.get_node_or_null("MarinaInland")
	var refits:Array=historic+inland.get_meta("inland_refitted82",[])
	var height_tiers:Dictionary={}
	var grounded:=0
	var sectors:Dictionary={}
	var space:PhysicsDirectSpaceState3D=world.stage.get_world_3d().direct_space_state
	for s:Dictionary in sites+refits:
		var q:Vector2=s.get("location",s.get("position",Vector2.INF))
		var point:Vector3=land.at(q)
		var hit:=space.intersect_ray(PhysicsRayQueryParameters3D.create(point+Vector3.UP*101.,point+Vector3.UP*.89,1))
		if not hit.is_empty() and (ward.is_ancestor_of(hit.collider) or harbor.is_ancestor_of(hit.collider) or inland.is_ancestor_of(hit.collider)):grounded+=1
		height_tiers[int(s.floors)]=true
		sectors[0 if q.x<1300 else (1 if q.x<1400 else 2)]=true
	expect(sites.size()>=10 and grounded==sites.size()+refits.size() and height_tiers.size()>=6 and sectors.size()==3 and refits.size()>=8,
		"mid- and high-rise design has collision, varied heights and spans three sectors (%d/%d solid roofs; %d new; %d refits; %d heights)" %
		[grounded,sites.size()+refits.size(),sites.size(),refits.size(),height_tiers.size()])
	expect(int(data.get("volumes",0))>40 and int(data.get("shops",0))>40 and float(data.get("court_area",0.))>1000. and int(data.get("canopies",0))>=4,
		"street level has deep shop frontage and multiple real public courts/canopies (%d built volumes, %d shop sections, %.1f sq m, %d canopies)" %
		[data.get("volumes",0),data.get("shops",0),data.get("court_area",0.),data.get("canopies",0)])
	var walked:=0
	var attempted:=0
	var supported:=0
	var probes:=0
	for key in ["paths","joins"]:
		var meter:=0.
		for route:PackedVector3Array in data.get(key,[]):
			for first in range(0,route.size()-1,17):
				var chunk:=route.slice(first,mini(first+18,route.size()))
				if chunk.size()<2:continue
				attempted+=1
				for j in range(1,chunk.size()):
					var a:=chunk[j-1]
					var b:=chunk[j]
					var along:=b-a
					var cross:=Vector3(-along.z,0,along.x).normalized()
					for center in [a,a.lerp(b,.5),b]:
						for lane in [-.27,0.,.27]:
							var q:Vector3=center+cross*float(lane)
							var hit:=space.intersect_ray(PhysicsRayQueryParameters3D.create(q+Vector3.UP*.62,q-Vector3.UP*.78,1))
							supported+=int(not hit.is_empty() and absf(hit.position.y-q.y)<.42 and not land.is_road_lane(Vector2(q.x,q.z),.09))
							probes+=1
				if await walk(chunk):walked+=1
				for i in range(1,chunk.size()):meter+=chunk[i-1].distance_to(chunk[i])
		print("BASIN82_WALK ",key," distance surveyed=",meter)
	expect(attempted>=6 and probes>80 and walked==attempted and supported==probes,
		"the actual player controller can traverse courts and joins (%d/%d walked, %d/%d clear sidewalk probes)" % [walked,attempted,supported,probes])
	print("MARINA_BASIN82_RESULT failures=",failures)
	quit(failures)
