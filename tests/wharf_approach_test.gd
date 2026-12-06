extends SceneTree
var failures:=0
func _initialize()->void: run.call_deferred()
func expect(ok:bool,label:String)->void:
	print(("PASS " if ok else "FAIL "),label)
	failures+=int(not ok)
func run()->void:
	change_scene_to_file("res://scenes/island/unhinged.tscn")
	await scene_changed
	var world:Node=current_scene
	world.settings.sound=false
	var land:Node3D=world.island
	var work:Node3D=land.get_node_or_null("WharfApproach65")
	expect(work!=null,"the approach is in the unified playable world")
	if work==null:
		quit(failures)
		return
	var route:PackedVector3Array=work.get_meta("wharf_route65",PackedVector3Array())
	var distance:float=work.get_meta("wharf_length65",0.)
	var tiles:int=work.get_meta("wharf_paving65",0)
	var stripes:int=work.get_meta("wharf_crossing65",0)
	var beds:int=work.get_meta("wharf_verge65",0)
	expect(route.size()>16 and distance>71.,"continuous arrival route")
	expect(tiles>=340 and beds>=6,"authored pavers and planting throughout the connection")
	expect(stripes>=9 and stripes<=15,"flush marked crossing through original coast road")
	expect(Vector2(route[0].x,route[0].z).distance_to(Vector2(-1414.3,-802.4))<.04 and
		Vector2(route[-1].x,route[-1].z).distance_to(Vector2(-1491.956543,-754.216614))<.04,
		"the existing dock path and regional sidewalk are the endpoints")
	expect(not land.is_road_lane(Vector2(route[0].x,route[0].z),.25) and not land.is_road_lane(Vector2(route[-1].x,route[-1].z),.25),"both joins stay off carriageway")
	world.civilians.process_mode=Node.PROCESS_MODE_DISABLED
	for c:CollisionObject3D in world.civilians.find_children("*","CollisionObject3D",true,false):
		c.collision_layer=0
		c.collision_mask=0
	expect(await walk(world,route),"normal player controls reach the coast sidewalk from the pier")
	route.reverse()
	expect(await walk(world,route),"normal player controls return from coast sidewalk to pier")
	print("WHARF_APPROACH length=",distance," slabs=",tiles," planting=",beds," zebra=",stripes," failures=",failures)
	quit(failures)

func walk(world:Node,route:PackedVector3Array)->bool:
	world.hero.global_position=route[0]+Vector3.UP*.13
	world.hero.velocity=Vector3.ZERO
	world.control.stick=Vector2.ZERO
	for i in 8:await physics_frame
	var n:=1
	var stall:=0
	for i in 4450:
		if n>=route.size():break
		var prior:Vector3=world.hero.global_position
		var delta:=route[n]-prior
		var d:=Vector3(delta.x,0.,delta.z).rotated(Vector3.UP,-world.camera.yaw)
		if d.length()<.50:
			n+=1
			continue
		world.control.stick=-Vector2(d.x,d.z).normalized()*.89
		await physics_frame
		stall=stall+1 if prior.distance_to(world.hero.global_position)<.005 else 0
		if stall>150:
			print("WHARF_STALL ",prior," remaining ",route[n])
			break
	world.control.stick=Vector2.ZERO
	return n>=route.size()
