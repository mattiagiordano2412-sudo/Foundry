extends SceneTree
var failures:=0
var scene:Node
func _initialize()->void:
	run.call_deferred()
func expect(ok:bool,what:String)->void:
	print(("PASS " if ok else "FAIL "),what)
	if not ok:failures+=1

func walk_path(path:PackedVector3Array)->bool:
	scene.hero.global_position=path[0]+Vector3.UP*.15
	scene.hero.velocity=Vector3.ZERO
	var i:=1
	var stalled:=0
	for tick in 2400:
		if i>=path.size():break
		var point:Vector3=scene.hero.global_position
		var here:=Vector2(point.x,point.z)
		var aim:=Vector2(path[i].x,path[i].z)
		if here.distance_to(aim)<.53:
			i+=1
			continue
		var d:=here.direction_to(aim)
		var stick:=Vector3(d.x,0,d.y).rotated(Vector3.UP,-scene.camera.yaw)
		scene.control.stick=-Vector2(stick.x,stick.z)
		await physics_frame
		var motion:Vector3=scene.hero.global_position-point
		stalled=stalled+1 if Vector2(motion.x,motion.z).length()<.006 else 0
		if stalled>150:
			print("Path stall ",scene.hero.global_position," next ",path[i])
			break
	scene.control.stick=Vector2.ZERO
	return i>=path.size()

func run()->void:
	change_scene_to_file("res://scenes/island/unhinged.tscn")
	await scene_changed
	scene=current_scene
	scene.settings.sound=false
	var land:Node3D=scene.island
	for i in 12:await physics_frame
	var court:Node3D=land.get_node_or_null("MarketCourtArt")
	expect(is_instance_valid(court),"Art installed on unified map's existing market court")
	if is_instance_valid(court):
		var score:int=court.get_meta("market_mounts_62",0)
		var tiles:int=court.get_meta("market_inlay_cells_62",0)
		var points:PackedVector3Array=court.get_meta("market_inlay_probe_62",PackedVector3Array())
		expect(score>110 and tiles>380 and tiles<2400,"Actual commercial faces and an inlaid pedestrian surface: %d fittings, %d slabs" % [score,tiles])
		var legal:=0
		for p in points:
			legal+=int(not land.is_road_lane(Vector2(p.x,p.z),.14))
		expect(legal==points.size() and legal>18,"New slabs stay out of verified road space (%d/%d)" % [legal,points.size()])
		expect(court.find_child("AtelierSolids",false,false).get_child_count()==0,"No street or doorway gained collision")
	var hood:Node3D=scene.outskirts.town.district.get_node_or_null("RaccordoOvestHood")
	expect(is_instance_valid(hood) and int(hood.get_meta("lived_in_fronts_62",0))==10,"All ten houses on the Hood ribbon are treated with a family-specific entrance")
	var route:=PackedVector3Array()
	for q in [Vector2(-1223,-265),Vector2(-1215,-263),Vector2(-1208,-258)]:
		route.append(land.at(q))
	expect(await walk_path(route),"Actual hero reaches the forecourt from the older western threshold")
	route.reverse()
	expect(await walk_path(route),"Actual hero can retrace the same route")
	expect(scene.fleet.cars.size()==30,"Vehicle inventory preserved")
	print("MARKET_HOOD_ART_RESULT failures=",failures)
	unload_current_scene()
	await process_frame
	quit(failures)
