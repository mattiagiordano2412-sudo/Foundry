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
	var work:Node3D=land.get_node_or_null("CivicMarketLink66")
	expect(work!=null,"civic link is present in the unified playable world")
	if work==null:
		quit(failures)
		return
	var route:PackedVector3Array=work.get_meta("civic_link_route",PackedVector3Array())
	var tiles:int=work.get_meta("civic_link_cells",0)
	var stripes:int=work.get_meta("civic_link_bars",0)
	var beds:int=work.get_meta("civic_link_mounts",0)
	var distance:=0.0
	for j in range(1,route.size()): distance+=route[j].distance_to(route[j-1])
	expect(route.size()==12 and distance>70.,"continuous walking line between the civic square and market")
	expect(tiles>500 and beds>=3,"plaza and market-side stone plus frontage details")
	expect(stripes>=9 and stripes<=20,"marked crossing through an existing traffic lane")
	expect(not land.is_road_lane(Vector2(route[0].x,route[0].z),.25) and not land.is_road_lane(Vector2(route[-1].x,route[-1].z),.25),"both plazas and the existing market entry remain off the road")
	world.civilians.process_mode=Node.PROCESS_MODE_DISABLED
	for c:CollisionObject3D in world.civilians.find_children("*","CollisionObject3D",true,false):
		c.collision_layer=0
		c.collision_mask=0
	expect(await walk(world,route),"normal player controls reach the market from the civic square")
	route.reverse()
	expect(await walk(world,route),"normal player controls return from market to the civic square")
	print("CIVIC_APPROACH length=",distance," slabs=",tiles," planting=",beds," zebra=",stripes," failures=",failures)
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
			print("CIVIC_STALL ",prior," remaining ",route[n])
			break
	world.control.stick=Vector2.ZERO
	return n>=route.size()
