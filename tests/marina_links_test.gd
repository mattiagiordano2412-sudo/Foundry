extends SceneTree
var world: Node
var failures := 0

func _initialize() -> void: run.call_deferred()
func expect(ok: bool,label:String) -> void:
	print(("PASS " if ok else "FAIL "),label)
	failures+=int(not ok)

func walk(trace: PackedVector2Array,max_ticks: int) -> bool:
	var a:=trace[0]
	world.hero.global_position=world.island.at(a)+Vector3.UP*.24
	world.hero.velocity=Vector3.ZERO
	var i:=1
	var stalled:=0
	for k in max_ticks:
		if i>=trace.size():
			break
		var goal:=trace[i]
		var point: Vector3=world.hero.global_position
		var delta:=Vector2(point.x,point.z).direction_to(goal)
		if Vector2(point.x,point.z).distance_to(goal)<.46:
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
		print("MARINA_STALL ",world.hero.global_position," next ",trace[i])
		for j in world.hero.get_slide_collision_count():
			var hit: KinematicCollision3D=world.hero.get_slide_collision(j)
			print(hit.get_collider().get_path()," ",hit.get_normal())
	return i>=trace.size()


func path_length(line:PackedVector2Array) -> float:
	var value:=0.0
	for i in range(1,line.size()):
		value+=line[i-1].distance_to(line[i])
	return value

func run() -> void:
	change_scene_to_file("res://scenes/island/unhinged.tscn")
	await scene_changed
	world=current_scene
	world.settings.sound=false
	world.civilians.clock_rate=0.0
	await physics_frame
	await physics_frame
	var marina:Node3D=world.island.get_node_or_null("ConnectedMarina")
	expect(is_instance_valid(marina),"Marina exists in the same playable island")
	if not is_instance_valid(marina):
		quit(failures)
		return
	var links:Array=marina.get_meta("walks",[])
	var lots:Array=marina.get_meta("marina_lots",[])
	var crossings:Array=marina.get_meta("marked_crossings",[])
	expect(links.size()==3 and lots.size()>=8 and crossings.size()>=3,"three walks, built frontage and marked crossings: %s / %s / %s" % [links.size(),lots.size(),crossings.size()])
	for key in ["Mercato delle Reti","Terrace Marina Club","Giardino della Darsena","Terrazza delle Barche"]:
		expect(world.civilians.all_activity_sites.has(key),"residents can choose %s" % key)
	var space:PhysicsDirectSpaceState3D=world.stage.get_world_3d().direct_space_state
	var collisions:=0
	var ground_misses:=0
	var distance:=0.0
	for line:PackedVector2Array in links:
		distance+=path_length(line)
		for i in range(line.size()):
			var fwd:=line[maxi(0,i-1)].direction_to(line[mini(i+1,line.size()-1)])
			for lat in [-.63,0.,.63]:
				var p:Vector3=world.island.at(line[i]+fwd.orthogonal()*float(lat))
				var ground_hit:=space.intersect_ray(PhysicsRayQueryParameters3D.create(p+Vector3.UP*.4,p-Vector3.UP*.85,1))
				var sweep:=PhysicsRayQueryParameters3D.create(p+Vector3.UP*2.36,p+Vector3.UP*.49,1)
				sweep.hit_from_inside=true
				var blocker:=space.intersect_ray(sweep)
				ground_misses+=int(ground_hit.is_empty())
				collisions+=int(not blocker.is_empty())
				if not blocker.is_empty():print("MARINA_BLOCK ",line[i]," ",blocker.collider.get_path())
	expect(distance>500.0 and ground_misses==0 and collisions==0,"continuous supported passages: %.2f m, %s missing ground, %s obstructions" % [distance,ground_misses,collisions])
	var index:=0
	for line:PackedVector2Array in links:
		index+=1
		expect(await walk(line,ceili(path_length(line)*42.0)),"player input completes route %d (%.1f m)" % [index,path_length(line)])
	var main:PackedVector2Array=links[0].duplicate()
	main.reverse()
	expect(await walk(main,ceili(path_length(main)*42.0)),"player can go directly from shore back to inner Marina")
	expect(world.fleet.cars.size()==30,"parking inventory remains intact")
	print("MARINA_RESULT failures=",failures)
	unload_current_scene()
	await process_frame
	quit(failures)
