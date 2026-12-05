extends SceneTree
var failures:=0
var world:Node

func _initialize() -> void: run.call_deferred()
func expect(ok:bool,label:String) -> void:
	print(("PASS " if ok else "FAIL "),label)
	failures+=int(not ok)

func walk(route:PackedVector3Array) -> bool:
	world.hero.global_position=route[0]+Vector3.UP*.15
	world.hero.velocity=Vector3.ZERO
	var i:=1
	var stalled:=0
	for tick in 3200:
		if i>=route.size(): break
		var point:Vector3=world.hero.global_position
		var here:=Vector2(point.x,point.z)
		var aim:=Vector2(route[i].x,route[i].z)
		if here.distance_to(aim)<.48:
			i+=1
			continue
		var d:=here.direction_to(aim)
		var steer:=Vector3(d.x,0,d.y).rotated(Vector3.UP,-world.camera.yaw)
		world.control.stick=-Vector2(steer.x,steer.z)
		await physics_frame
		var motion:Vector3=world.hero.global_position-point
		stalled=stalled+1 if Vector2(motion.x,motion.z).length()<.006 else 0
		if stalled>150:
			print("Path stall ",world.hero.global_position," next ",route[i])
			for j in world.hero.get_slide_collision_count():
				var hit:KinematicCollision3D=world.hero.get_slide_collision(j)
				print(hit.get_collider().get_path()," / ",hit.get_normal())
			break
	world.control.stick=Vector2.ZERO
	return i>=route.size()


func world_route(local:PackedVector3Array,district:Node3D) -> PackedVector3Array:
	var result:=PackedVector3Array()
	for p in local:result.append(district.to_global(p))
	return result


func walk_both(local:PackedVector3Array,district:Node3D) -> bool:
	var path:=world_route(local,district)
	var forward:=await walk(path)
	path.reverse()
	var back:=await walk(path)
	return forward and back

func run() -> void:
	change_scene_to_file("res://scenes/island/unhinged.tscn")
	await scene_changed
	world=current_scene
	world.settings.sound=false
	if is_instance_valid(world.civilians): world.civilians.clock_rate=0.0
	await physics_frame
	await physics_frame
	var district:Node3D=world.outskirts.town.district
	var street:=district.get_node_or_null("ViaDelCampo")
	expect(is_instance_valid(street),"Hood main street still belongs to the unified map")
	if not is_instance_valid(street):
		quit(failures)
		return
	expect(int(street.get_meta("hood_fronts",0))==6 and int(street.get_meta("sidewalk_sections",0))==10,
		"Both sides of the five existing sidewalk stretches keep their profile and six frontages meet them")
	expect(await walk_both(street.get_meta("court_approach"),district),
		"Original campetto remains reachable in both directions from the main street")
	expect(await walk_both(street.get_meta("corner_street"),district),
		"Side street is crossed on foot from the old sidewalk with no blocked thresholds")
	expect(await walk_both(street.get_meta("barber_approach"),district),
		"Player walks up to the barber porch and back to the existing sidewalk")
	var fronts:=PackedVector3Array([Vector3(5.96,.14,-11.1),Vector3(6.10,.14,-14.5),
		Vector3(6.05,.14,-19.5),Vector3(5.41,.14,-21.0),Vector3(5.39,.14,-24.60),
		Vector3(6.04,.14,-26.6),Vector3(6.01,.14,-31.0)])
	expect(await walk_both(fronts,district),"Both shops remain connected along the original sidewalk")
	expect(is_instance_valid(district.get_node_or_null("ViaDelleBotteghe")) and world.fleet.cars.size()==30,
		"Prior Hood scene and the full parking inventory remain intact")
	print("HOOD_MAIN_STREET_RESULT failures=",failures)
	unload_current_scene()
	await process_frame
	quit(failures)
