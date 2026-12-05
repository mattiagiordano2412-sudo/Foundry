extends SceneTree
const Layout := preload("res://scripts/island/outskirts_layout.gd")
const Catalog := preload("res://scripts/civilians/catalog.gd")
const Town := preload("res://scripts/forest_town/town_geometry.gd")
var failures := 0
var scene: Node

func _initialize() -> void: run.call_deferred()

func expect(value: bool, label_name: String) -> void:
	print(("PASS " if value else "FAIL "),label_name)
	failures+=int(not value)

func frames(n: int) -> void:
	for i in n:
		await physics_frame

func point(v: Vector2) -> Vector3:
	return Vector3(v.x,Layout.ORIGIN.y+.15,v.y)

func drive(car: SandboxVehicle,route: PackedVector2Array,speed: float) -> bool:
	var parking:=car.spawn_pose
	var a:=route[0]
	var direction:=a.direction_to(route[1])
	car.park_at(Vector3(a.x,scene.island.ground(a)+.21,a.y),atan2(direction.x,direction.y))
	scene.fleet.enter(car)
	await frames(9)
	var start:=car.global_position
	var prior:=start
	var length:=0.0
	var max_single:=0.0
	var stops:=0
	var next:=1
	var went_to_hood:=false
	var went_to_pine:=false
	for tick in 9600:
		var p := Vector2(car.global_position.x,car.global_position.z)
		var d:=prior.distance_to(car.global_position)
		max_single=maxf(max_single,d)
		length+=d
		prior=car.global_position
		went_to_hood=went_to_hood or p.distance_to(Layout.HOOD)<26.0
		went_to_pine=went_to_pine or p.distance_to(Layout.PINE)<13.0
		while next<route.size() and p.distance_to(route[next])<2.8:
			next+=1
		if next>=route.size():
			break
		var goal:=route[next]
		var line:=p.direction_to(goal)
		var yaw:=atan2(line.x,line.y)
		var steer:=-angle_difference(car.rotation.y,yaw)*2.65
		var turn:=clampf(absf(steer),0.0,1.0)
		var needed:=lerpf(speed,speed*.62,turn)
		scene.control.stick=Vector2(clampf(steer,-.92,.92),-clampf((needed-car.speed)*.43,0.0,.95))
		stops=stops+1 if car.speed<.18 else 0
		if stops>115 or car.global_position.y<-.50 or current_scene!=scene or scene.fleet.active!=car:
			print("UNIFIED_DRIVE_STOP ",p," goal ",goal," stopped ",stops)
			for i in car.get_slide_collision_count():
				var hit:=car.get_slide_collision(i)
				print("  collision ",hit.get_collider().get_path()," at ",hit.get_position())
			break
		await physics_frame
	scene.control.stick=Vector2.ZERO
	print("UNIFIED_DRIVE ",snappedf(length,.01),"m max_step=",snappedf(max_single,.001)," reached=",next>=route.size(),
		" Pine=",went_to_pine," Hood=",went_to_hood)
	scene.fleet.leave_to(scene.home)
	car.transform=parking
	car.spawn_pose=parking
	return next>=route.size() and max_single<.60 and went_to_pine and went_to_hood

func verify_road() -> void:
	var land: Node3D=scene.island
	var path: PackedVector2Array=land.smooth_route(Layout.COUNTY_ROAD,false)
	var space:=land.get_world_3d().direct_space_state
	var missed:=0
	var grade:=0.
	var old:=INF
	for i in path.size():
		var p:=path[i]
		var expected:float=land.ground(p)
		var ray:=PhysicsRayQueryParameters3D.create(Vector3(p.x,expected+2.,p.y),Vector3(p.x,expected-.8,p.y),1)
		var hit:=space.intersect_ray(ray)
		if hit.is_empty():
			missed+=1
			continue
		var actual:float=hit.position.y
		missed+=int(absf(expected-actual)>.28)
		if absf(expected-actual)>.28:
			print("COUNTY_GRADE_MISMATCH ",p," ground=",expected," hit=",actual," ",hit.collider.name)
		if i>0 and is_finite(old):
			grade=maxf(grade,absf(actual-old)/maxf(.1,path[i-1].distance_to(p)))
		old=actual
	expect(missed==0 and grade<.22,"County Road is continuous and driveable, floor misses=%d max grade=%.3f" % [missed,grade])
	expect(land.is_road_lane(Layout.COUNTY_ROAD[3]),"new road is indexed by the same surface system")

func run() -> void:
	change_scene_to_file("res://scenes/island/unhinged.tscn")
	await scene_changed
	scene=current_scene
	scene.settings.sound=false
	scene.control.desktop=false
	scene.civilians.clock_rate=0.0
	scene.day_night.set_hour(17.0)
	await frames(20)
	var land: Node3D=scene.island
	var town: Town=scene.outskirts.town
	expect(town.is_inside_tree() and land.has_meta(&"outskirts_connected"),"original Pine Creek and Hood geography live inside the large island")
	expect(scene.hud.alternate_map_title.is_empty() and scene.hud.island_switch_title.is_empty(),"free-roam pause menu no longer offers the duplicate maps")
	expect(scene.minimap.local_venues.any(func(d: Dictionary)->bool:return d.label=="PINE CREEK") and
		scene.minimap.local_venues.any(func(d: Dictionary)->bool:return d.label=="PIAZZETTA 17"),
		"both districts and their POIs use the single island minimap")
	expect(scene.fleet.cars.size()==30,"all parking spots survive with one shared vehicle manager")
	var records:={}
	for z in Catalog.zones(&"unified",true):
		for person in z.people:
			records[person.id]=true
	expect(records.size()==400 and scene.civilians.activity_sites.has(21) and scene.civilians.activity_sites.has(24),
		"carry all 400 individual residents and the local hangouts into one map")
	var group := PackedVector2Array()
	var county: PackedVector2Array=land.smooth_route(Layout.COUNTY_ROAD,false)
	var first: Vector2=county[-1]
	group.append(first+Vector2(0.0,12.0))
	county.reverse()
	group.append_array(county)
	# County entry in local town coordinates; both sectors are reached without any reset.
	for p in [Vector2(0,28),Vector2(0,14),Vector2(0,0),Vector2(0,-18),Vector2(0,-33),
			Vector2(0,-45),Vector2(0,-51),Vector2(-1,-57),Vector2(-4,-62),Vector2(-10,-67),
			Vector2(-16,-69.5),Vector2(-23,-70),Vector2(-35,-70),Vector2(-53,-70),
			Vector2(-69,-70),Vector2(-86,-70),Vector2(-102,-70)]:
		group.append(p+Layout.OFFSET)
	verify_road()
	expect(await drive(scene.fleet.cars[6],group,8.0),"Metropoli → Pine Creek → Hood in one scene with real simulated controls")
	group.reverse()
	expect(await drive(scene.fleet.cars[3],group,7.8),"Hood → Pine Creek → Metropoli in the same scene")
	scene.hero.reset_at(point(Layout.PIAZZA))
	await frames(85)
	var count:=0
	for person in scene.civilians.active.values():
		if person.global_position.distance_to(scene.hero.global_position)<48.0:
			count+=1
	expect(count>=2 and scene.civilians.active.size()<=16,"translated Hood civilians stream within the original mobile budget")
	print("UNIFIED_RESULT failures=",failures)
	unload_current_scene()
	await frames(5)
	quit(failures)
