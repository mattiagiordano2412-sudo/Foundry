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
	world.day_night.set_hour(21.25)
	await physics_frame
	await physics_frame
	var land:Node3D=world.island
	var ward:=land.get_node_or_null("LidoCitywall81") as Node3D
	expect(is_instance_valid(ward),"the coastal blocks are part of the original island")
	if not ward:
		quit(failures)
		return
	var data:Dictionary=ward.get_meta("citywall81",{})
	var sites:Array=data.get("plots",[])
	var paths:Array=data.get("paths",[])
	var height_tiers:Dictionary={}
	var grounded:=0
	var sectors:Dictionary={}
	var space:PhysicsDirectSpaceState3D=world.stage.get_world_3d().direct_space_state
	for s:Dictionary in sites:
		var q:Vector2=s.location
		var point:Vector3=land.at(q)
		var hit:=space.intersect_ray(PhysicsRayQueryParameters3D.create(point+Vector3.UP*64.,point+Vector3.UP*.89,1))
		if not hit.is_empty() and ward.is_ancestor_of(hit.collider):grounded+=1
		height_tiers[int(s.floors)]=true
		sectors[0 if q.x<-250 else (1 if q.x<0 else 2)]=true
	expect(sites.size()>=17 and grounded==sites.size() and height_tiers.size()>=6 and sectors.size()==3 and int(data.get("replaced",0))>=8,
		"coastal block redesign is actual volume across all three sectors (%d/%d solid buildings, %d heights, %d remodeled)" % [grounded,sites.size(),height_tiers.size(),data.get("replaced",0)])
	expect(int(data.get("volumes",0))>40 and int(data.get("shops",0))>55 and float(data.get("arterial_walk",0.))>450.,
		"ground floor frontage, tiered courtyard massing and real boulevard walks")
	var accessible:=0
	var used:=0
	var supported:=0
	var probes:=0
	for route:PackedVector3Array in paths:
		if route.size()<2:continue
		for point in route:
			var hit:=space.intersect_ray(PhysicsRayQueryParameters3D.create(point+Vector3.UP*.59,point-Vector3.UP*.78,1))
			supported+=int(not hit.is_empty() and hit.position.y<point.y+.26 and not land.is_road_lane(Vector2(point.x,point.z),.14))
			probes+=1
		if await walk(route):accessible+=1
		used+=1
	expect(used>=10 and probes>100 and supported==probes,"established drive lanes remain clear and approaches are sound: %d/%d" % [supported,probes])
	expect(accessible==used and float(data.get("metres",0.))>170.,"normal controls enter the built block thresholds: %d/%d" % [accessible,used])
	var parallel:Array=data.get("street_routes",[])
	var total_walked:=0
	var checked:=0
	for route:PackedVector3Array in parallel:
		for first in range(0,route.size()-1,20):
			var chunk:=route.slice(first,mini(first+21,route.size()))
			if chunk.size()<2:continue
			checked+=1
			if await walk(chunk):total_walked+=1
	expect(float(data.get("street_metres",0.))>98. and checked>=3 and total_walked==checked,
		"actual landward promenade links, split honestly around existing roads: %.1f m, %d/%d segments" %
		[data.get("street_metres",0.),total_walked,checked])
	print("LIDO_CITYWALL81_RESULT failures=",failures)
	quit(failures)
