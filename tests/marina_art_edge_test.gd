extends SceneTree
var failures:=0
var world:Node

func _initialize() -> void: run.call_deferred()
func expect(ok:bool,label:String) -> void:
	print(("PASS " if ok else "FAIL "),label)
	failures+=int(not ok)

func walk(route:PackedVector3Array,minimum_y:=.56) -> bool:
	world.hero.global_position=route[0]+Vector3.UP*.15
	world.hero.velocity=Vector3.ZERO
	var i:=1
	var stalled:=0
	for tick in 13900:
		if i>=route.size(): break
		var point:Vector3=world.hero.global_position
		var here:=Vector2(point.x,point.z)
		var aim:=Vector2(route[i].x,route[i].z)
		if here.distance_to(aim)<.52:
			i+=1
			continue
		var d:=here.direction_to(aim)
		var steer:=Vector3(d.x,0,d.y).rotated(Vector3.UP,-world.camera.yaw)
		world.control.stick=-Vector2(steer.x,steer.z)
		await physics_frame
		var motion:Vector3=world.hero.global_position-point
		stalled=stalled+1 if Vector2(motion.x,motion.z).length()<.006 else 0
		if stalled>150 or world.hero.global_position.y<minimum_y:
			print("HARBOR ART stall ",world.hero.global_position," next ",route[i])
			for j in world.hero.get_slide_collision_count():
				var hit:KinematicCollision3D=world.hero.get_slide_collision(j)
				print(hit.get_collider().get_path()," / ",hit.get_normal())
			break
	world.control.stick=Vector2.ZERO
	return i>=route.size()

func run() -> void:
	change_scene_to_file("res://scenes/island/unhinged.tscn")
	await scene_changed
	world=current_scene
	world.settings.sound=false
	world.civilians.clock_rate=0.0
	await physics_frame
	await physics_frame
	var art:Node3D=world.island.get_node_or_null("MarinaArtEdge")
	expect(is_instance_valid(art),"art pass exists in unified map")
	if not is_instance_valid(art):
		quit(failures)
		return
	var route:PackedVector3Array=art.get_meta("harbor_walk")
	var join:PackedVector3Array=art.get_meta("harbor_access")
	var lots:Array=art.get_meta("harbor_lots")
	var length_value:=0.0
	for i in range(1,route.size()):
		length_value+=route[i-1].distance_to(route[i])
	var high:=0
	var low:=0
	var families:Dictionary={}
	for l:Dictionary in lots:
		families[l.shape]=true
		high+=int(float(l.height)>16.)
		low+=int(float(l.height)<13.)
	expect(length_value>215 and high>=2 and low>=3 and families.size()>=4,
		"terrace and two distinct planes of architecture: %.1f m, %s high, %s low, %s families" %[length_value,high,low,families.size()])
	var floor:PhysicsDirectSpaceState3D=world.stage.get_world_3d().direct_space_state
	var misses:=0
	var clips:=0
	for i in range(1,route.size()):
		var p:=route[i-1].lerp(route[i],.5)
		var ray:=PhysicsRayQueryParameters3D.create(p+Vector3.UP*.6,p-Vector3.UP*.3,1)
		var lost:=floor.intersect_ray(ray).is_empty()
		misses+=int(lost)
		if lost:print("MISSING_SUPPORT ",p)
		var xz:=Vector2(p.x,p.z)
		clips+=int(world.island.is_road_lane(xz,.9))
	expect(misses==0 and clips==0,"continuous physical deck outside vehicle lanes (gaps=%d lanes=%d)" % [misses,clips])
	var dock:PackedVector3Array=art.get_meta("berth_walk")
	expect(await walk(dock,-1.40),"player reaches original berths from the retaining quay")
	dock.reverse()
	expect(await walk(dock,-1.40),"player can return from an original berth onto the quay")
	var all:=join.duplicate()
	all.append_array(route.slice(1))
	expect(await walk(all),"player walks from the existing Terrace of Boats from end to end")
	all.reverse()
	expect(await walk(all),"the whole route is playable in reverse")

	expect(world.fleet.cars.size()==30,"parking inventory remains intact")
	print("MARINA_ART_EDGE_RESULT failures=",failures)
	unload_current_scene()
	await process_frame
	quit(failures)
