extends SceneTree
var world: Node
var failures:=0
func _initialize() -> void: run.call_deferred()
func expect(ok: bool,msg: String) -> void:
	print(("PASS " if ok else "FAIL "),msg)
	failures+=int(not ok)
func visit(town: Node3D,trace: PackedVector2Array) -> bool:
	var start:=trace[0]
	world.hero.global_position=town.to_global(Vector3(start.x,.16,start.y))
	world.hero.velocity=Vector3.ZERO
	var invalid:=0
	var j:=1
	var countdown:=0
	while j<trace.size() and countdown<3400:
		var next:=trace[j]
		var goal:=town.to_global(Vector3(next.x,.12,next.y))
		var delta:Vector3=goal-world.hero.global_position
		var forward:=Vector3(delta.x,0,delta.z).rotated(Vector3.UP,-world.camera.yaw)
		if forward.length()<.40:
			j+=1
			continue
		world.control.stick=-Vector2(forward.x,forward.z).normalized()*minf(1.0,forward.length()+.46)
		invalid+=int(world.hero.global_position.y<.56)
		countdown+=1
		await physics_frame
	world.control.stick=Vector2.ZERO
	if j<trace.size():
		print("FOOT_TRAVEL_STALL ",town.to_local(world.hero.global_position)," goal ",trace[j])
		for i in world.hero.get_slide_collision_count():
			var hit: KinematicCollision3D=world.hero.get_slide_collision(i)
			print(hit.get_collider().get_path()," norm ",hit.get_normal())
	print("FOOT_TRAVEL ticks=",countdown," steps=",j,"/",trace.size()," ground_errors=",invalid)
	return j>=trace.size() and invalid==0
func run() -> void:
	change_scene_to_file("res://scenes/island/unhinged.tscn")
	await scene_changed
	world=current_scene
	world.settings.sound=false
	world.civilians.clock_rate=0.0
	var town:Node3D=world.outskirts.town
	var trace:PackedVector2Array=town.get_node("PineCreek_District_Atelier").get_meta("county_footway_trace",PackedVector2Array())
	expect(trace.size()>=17,"continuous county pedestrian route uses original road grade")
	if trace.size()<17:
		quit(failures)
		return
	var d:=0.0
	var over:=0
	for i in range(1,trace.size()):
		var a:=trace[i-1]
		var b:=trace[i]
		d+=a.distance_to(b)
		var p:=town.to_global(Vector3((a.x+b.x)*.5,0,(a.y+b.y)*.5))
		over+=int(world.island.is_road_lane(Vector2(p.x,p.z),.14))
	print("FOOTWAY_METRES ",d," lane_conflicts=",over)
	expect(d>=82 and over<=3,"walking lane is outside most driving geometry, including the bridge")
	expect(await visit(town,trace),"walk from the cabins toward Hood without falling or hitting the scenery")
	trace.reverse()
	expect(await visit(town,trace),"walk the reverse route from Hood toward the cabins")
	print("COUNTY_FOOTWAY_RESULT failures=",failures)
	unload_current_scene()
	await process_frame
	quit(failures)
