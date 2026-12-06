extends SceneTree
var failures:=0
func _initialize()->void: run.call_deferred()
func expect(ok:bool,copy:String)->void:
	print(("PASS " if ok else "FAIL "),copy)
	failures+=int(not ok)

func run()->void:
	change_scene_to_file("res://scenes/island/unhinged.tscn")
	await scene_changed
	var land:Node3D=current_scene.island
	var dock:Node3D=land.get_node_or_null("TransitDock_District_Atelier")
	var dept:Node3D=land.get_node_or_null("DepotFrontages")
	expect(is_instance_valid(dock) and is_instance_valid(dept),"two authored work fronts belong to the single map")
	if dock==null or dept==null:
		quit(failures)
		return
	var slabs:int=dock.get_meta("dock_apron64",0)
	var pendants:int=dock.get_meta("dock_rigging64",0)
	var factories:PackedVector3Array=dept.get_meta("sheeted_sheds64",PackedVector3Array())
	var lanes:int=dept.get_meta("loading_paint64",0)
	expect(slabs>=140 and pendants==6,"port canopy has a continuous stone apron and mounted boat equipment")
	var central:=false
	var pass_from:=Vector3.ZERO
	var pass_to:=Vector3.ZERO
	for segment:Array in dock.get_meta("atelier_clearance",[]):
		if segment.size()!=2: continue
		var a:Vector3=dock.to_global(segment[0])
		var b:Vector3=dock.to_global(segment[1])
		if absf(a.z+812.6)<.02 and absf(b.z+812.6)<.02 and absf(a.x-b.x)>7.6:
			central=true
			pass_from=a
			pass_to=b
	expect(central,"original center walkthrough retains both endpoints")
	expect(factories.size()==2,"sheeting fixed to both actual existing industrial ends")
	expect(lanes>=17,"painted loading approach and drain remain outside carriageway")
	for p:Vector3 in factories:
		expect(p.distance_to(Vector3(-579.1226,1.40,544.6296))<.20 or p.distance_to(Vector3(-544.7937,1.40,541.9349))<.20,
			"shell geometry uses the retained building position")
	if central:
		# Separate authored static clearance from a civilian standing at a counter.
		current_scene.civilians.process_mode=Node.PROCESS_MODE_DISABLED
		for traffic:CollisionObject3D in current_scene.civilians.find_children("*","CollisionObject3D",true,false):
			traffic.collision_layer=0
			traffic.collision_mask=0
		expect(await walk_center(current_scene,pass_from,pass_to),"player crosses working canopy with regular input when not blocked by a civilian")
	print("WORKFRONT_ART apron_cells=",slabs," dock_rigging=",pendants," shells=",factories.size()," lot_marks=",lanes)
	quit(failures)


func walk_center(world:Node,a:Vector3,b:Vector3)->bool:
	world.hero.global_position=a+Vector3.UP*.17
	world.hero.velocity=Vector3.ZERO
	for i in 8: await physics_frame
	for i in 620:
		var remaining:Vector3=b-world.hero.global_position
		var step:=Vector3(remaining.x,0,remaining.z).rotated(Vector3.UP,-world.camera.yaw)
		if step.length()<.37:
			world.control.stick=Vector2.ZERO
			return true
		world.control.stick=-Vector2(step.x,step.z).normalized()*.84
		await physics_frame
	world.control.stick=Vector2.ZERO
	return false
