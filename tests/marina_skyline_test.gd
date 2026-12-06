extends SceneTree
var failures:=0
var world:Node

func _initialize() -> void: run.call_deferred()

func expect(ok:bool,message:String) -> void:
	print(("PASS " if ok else "FAIL "),message)
	failures+=int(not ok)

func walk(route:PackedVector3Array) -> bool:
	world.hero.global_position=route[0]+Vector3.UP*.13
	world.hero.velocity=Vector3.ZERO
	var i:=1
	var stalled:=0
	for tick in 6100:
		if i>=route.size():break
		var point:Vector3=world.hero.global_position
		var here:=Vector2(point.x,point.z)
		var aim:=Vector2(route[i].x,route[i].z)
		if here.distance_to(aim)<.54:
			i+=1
			continue
		var d:=here.direction_to(aim)
		var steer:=Vector3(d.x,0,d.y).rotated(Vector3.UP,-world.camera.yaw)
		world.control.stick=-Vector2(steer.x,steer.z)
		await physics_frame
		var motion:Vector3=world.hero.global_position-point
		stalled=stalled+1 if Vector2(motion.x,motion.z).length()<.006 else 0
		if stalled>150 or world.hero.global_position.y<.56:break
	world.control.stick=Vector2.ZERO
	return i>=route.size()

func run() -> void:
	change_scene_to_file("res://scenes/island/unhinged.tscn")
	await scene_changed
	world=current_scene
	world.settings.sound=false
	world.day_night.set_hour(21.14)
	await physics_frame
	await physics_frame
	var art:Node3D=world.island.get_node_or_null("MarinaArtEdge")
	expect(is_instance_valid(art),"Marina skyline belongs to the existing unified map")
	if not is_instance_valid(art):
		quit(failures)
		return
	var quays:PackedVector3Array=art.get_meta("harbor_walk")
	var buildings:Array=art.get_meta("harbor_lots")
	var top:=0.0
	var major:=0
	var seen:Dictionary={}
	for l:Dictionary in buildings:
		top=maxf(top,l.height)
		major+=int(l.floors>=10)
		seen[l.shape]=true
	expect(buildings.size()>=7 and seen.size()>=5 and major==2 and top>49.,
		"Seven coastal lots, five forms, two high points (%.1f m)" % top)
	var curves:Array=art.find_children("CoastRounded*","MultiMeshInstance3D",true,false)
	expect(curves.size()>=3,"Rounded slab geometry is instanced, not extra building scenes")
	var space:PhysicsDirectSpaceState3D=world.stage.get_world_3d().direct_space_state
	var legal:=0
	for p in quays:
		# A ray exactly on a tessellated seam can miss on both releases.
		# Probe the size of one heel on both sides, plus the centre.
		var support:=false
		for off in [Vector3.ZERO,Vector3(.10,0.,0.),Vector3(-.10,0.,0.),Vector3(0.,0.,.10),Vector3(0.,0.,-.10)]:
			var under:=space.intersect_ray(PhysicsRayQueryParameters3D.create(p+off+Vector3.UP*.39,p+off-Vector3.UP*.23,1))
			support=support or not under.is_empty()
		var over:=space.intersect_ray(PhysicsRayQueryParameters3D.create(p+Vector3.UP*.63,p+Vector3.UP*2.15,1))
		if support and over.is_empty(): legal+=1
	expect(legal==quays.size(),"Existing walking spine remains open and supported at %d/%d points" % [legal,quays.size()])
	expect(is_instance_valid(art.get_node_or_null("MarinaPromenadeRhythm")),"The quay line has dedicated, batched lamp lenses")
	var mini_route:PackedVector3Array=quays.slice(4,43)
	expect(await walk(mini_route),"Player traverses the waterfront with normal controls after dark")
	expect(world.fleet.cars.size()==30,"Vehicle arrivals and parking remain intact")
	var touched:=0
	for row in world.island.get_meta("map_audit_tree_resolved",[]):
		var old:=Vector2(row[0].x,row[0].z)
		if int(row[3])==1 and old.distance_to(Vector2(1258,1127))<12.5 and bool(row[6]):
			touched+=1
	expect(touched>=1,"Coral Surf palms relocated by building clearance: %d" % touched)
	print("MARINA_SKYLINE_RESULT failures=",failures)
	unload_current_scene()
	await process_frame
	quit(failures)
