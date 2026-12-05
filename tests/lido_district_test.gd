extends SceneTree
var world: Node
var failures := 0

func _initialize() -> void: run.call_deferred()
func expect(ok: bool,label:String) -> void:
	print(("PASS " if ok else "FAIL "),label)
	failures+=int(not ok)

func walk(trace: PackedVector2Array,max_ticks: int) -> bool:
	var a:=trace[0]
	world.hero.global_position=world.island.at(a)+Vector3.UP*.15
	world.hero.velocity=Vector3.ZERO
	var i:=1
	var stalled:=0
	for k in max_ticks:
		if i>=trace.size():
			break
		var goal:=trace[i]
		var point: Vector3=world.hero.global_position
		var delta:=Vector2(point.x,point.z).direction_to(goal)
		if Vector2(point.x,point.z).distance_to(goal)<.56:
			i+=1
			continue
		var steer:=Vector3(delta.x,0,delta.y).rotated(Vector3.UP,-world.camera.yaw)
		world.control.stick=-Vector2(steer.x,steer.z)
		await physics_frame
		var moved: Vector3=world.hero.global_position-point
		stalled=stalled+1 if Vector2(moved.x,moved.z).length()<.006 else 0
		if stalled>130 or world.hero.global_position.y<-2.37:
			break
	world.control.stick=Vector2.ZERO
	if i<trace.size():
		print("LIDO_STALL ",world.hero.global_position," next ",trace[i])
		for j in world.hero.get_slide_collision_count():
			var hit: KinematicCollision3D=world.hero.get_slide_collision(j)
			print(hit.get_collider().get_path()," ",hit.get_normal())
	return i>=trace.size()

func run() -> void:
	change_scene_to_file("res://scenes/island/unhinged.tscn")
	await scene_changed
	world=current_scene
	world.settings.sound=false
	world.civilians.clock_rate=0.0
	var lido: Node3D=world.island.get_node_or_null("ConnectedLido")
	expect(is_instance_valid(lido),"the new Lido layout loads as part of the only island")
	if not is_instance_valid(lido):
		quit(failures)
		return
	var links: Array=lido.get_meta("planned_links")
	expect(links.size()==4,"one seaside route and three actual joins")
	var trace: PackedVector2Array=links[0]
	var km:=0.0
	var water:=0
	var lane:=0
	for i in range(1,trace.size()):
		km+=trace[i-1].distance_to(trace[i])
		var q:=trace[i-1].lerp(trace[i],.5)
		water+=int(world.island.ground(q)<-2.15)
		lane+=int(world.island.is_road_lane(q,.30))
	print("LIDO_DISTANCE ",km," water_cells=",water," traffic_cells=",lane)
	expect(km>=240.0 and water==0 and lane==0,"main promenade is long, out of the water and outside the car lanes")
	expect(await walk(trace,9800),"walk the whole beach route with normal player controls")
	for j in range(1,links.size()):
		expect(await walk(links[j],2300),"walk the access %d from the landward path" % j)
	expect(world.civilians.all_activity_sites.has("Padiglione del Sale"),"new pavilion added as a place for NPC activity")
	print("LIDO_DISTRICT_RESULT failures=",failures)
	unload_current_scene()
	await process_frame
	quit(failures)
