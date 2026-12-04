extends SceneTree

var scene: Node
var failures := 0

func _initialize() -> void:
	call_deferred(&"run")

func frames(count: int) -> void:
	for i in count:
		await physics_frame

func expect(value: bool, message: String) -> void:
	print(("PASS " if value else "FAIL ")+message)
	failures += int(not value)

func network_length(routes: Array[PackedVector2Array]) -> float:
	var result := 0.0
	for route in routes:
		for i in range(1,route.size()):
			result += route[i-1].distance_to(route[i])
	return result

func road_floor(point: Vector2, height: float) -> Dictionary:
	return scene.get_world_3d().direct_space_state.intersect_ray(
		PhysicsRayQueryParameters3D.create(Vector3(point.x,height+2,point.y),Vector3(point.x,height-2,point.y),1))

func drive(car: SandboxVehicle, route: PackedVector2Array, cruising_speed := 17.0) -> bool:
	var next := 1
	var stalled := 0
	for tick in 9300:
		var point := Vector2(car.position.x,car.position.z)
		while next<route.size() and point.distance_to(route[next])<5.4:
			next += 1
		if next>=route.size():
			scene.control.stick = Vector2.ZERO
			print("Drive finished after ",tick," physics ticks")
			return true
		var goal := route[next]
		var error := point.distance_to(Geometry2D.get_closest_point_to_segment(point,route[next-1],goal))
		var heading := point.direction_to(goal)
		var steering := -angle_difference(car.rotation.y,atan2(heading.x,heading.y))*2.35
		var gas := clampf((cruising_speed-car.speed)*.27,0.0,1.0)*lerpf(1.0,.62,clampf(absf(steering),0,1))
		scene.control.stick = Vector2(clampf(steering,-.9,.9),-gas)
		stalled = stalled+1 if car.speed<.2 else 0
		if error>12.0 or stalled>115 or car.position.y < -2.0:
			print("Drive stopped at ",point," heading to ",goal," y=",car.position.y," speed=",car.speed," error=",error)
			for index in car.get_slide_collision_count():
				var hit := car.get_slide_collision(index)
				var body := hit.get_collider() as CollisionObject3D
				if not body:
					continue
				var shape := body.shape_owner_get_owner(body.shape_find_owner(hit.get_collider_shape_index())) as CollisionShape3D
				print("  Contact ",hit.get_position()," ",body.get_path()," ",shape.global_position if shape else "")
			break
		await physics_frame
	scene.control.stick = Vector2.ZERO
	return false

func walk(from: Vector3, to: Vector2, max_frames: int) -> bool:
	scene.hero.reset_at(from)
	await frames(9)
	for tick in max_frames:
		var position: Vector3 = scene.hero.global_position
		var offset := Vector3(to.x-position.x,0,to.y-position.z)
		if offset.length()<.6:
			scene.control.stick = Vector2.ZERO
			return scene.hero.is_on_floor()
		var local: Vector3 = offset.rotated(Vector3.UP,-scene.camera.yaw)
		scene.control.stick = -Vector2(local.x,local.z).limit_length()
		await physics_frame
	scene.control.stick = Vector2.ZERO
	print("Walk stopped at ",scene.hero.global_position," heading to ",to)
	return false

func find_route_index(route: PackedVector2Array, target: Vector2) -> int:
	var distance := INF
	var index := 0
	for i in route.size():
		var offset := route[i].distance_squared_to(target)
		if offset<distance:
			distance = offset
			index = i
	return index

func drive_section(car: SandboxVehicle, route: PackedVector2Array, cruising_speed := 17.0) -> bool:
	var start := route[0]
	var direction := start.direction_to(route[1])
	car.park_at(Vector3(start.x,scene.island.road_height(start,12)+.13,start.y),atan2(direction.x,direction.y))
	scene.fleet.enter(car)
	var reached := await drive(car,route,cruising_speed)
	scene.fleet.leave_to(scene.home)
	return reached

func run() -> void:
	change_scene_to_file("res://scenes/island/unhinged.tscn")
	await scene_changed
	scene = current_scene
	if not scene.get("fleet") or not scene.get("island"):
		expect(false,"regional scene boots through the usual entry point")
		quit(1)
		return
	scene.settings.sound = false
	var land: Node = scene.island
	await frames(24)
	var road: float = network_length(land.road_segments)
	var trails: float = network_length(land.walking_routes)
	var groups := {}
	for item in land.inventory:
		groups[item.kind] = groups.get(item.kind,0)+1
	print("METRIC slope-filtered terrain cells %.3f km2; roads %.3f km; dedicated paths %.3f km" % [land.counted_area/1000000.0,road/1000.0,trails/1000.0])
	print("METRIC new inventory ",groups)
	expect(land.counted_area>=6000000,"terrain classified as land with <=25 degree slope exceeds 6 km²")
	expect(road>=12000.0,"road centreline network exceeds 12 km")
	expect(trails>=8000.0,"pedestrian centreline network exceeds 8 km")
	expect(scene.hero.is_on_floor(),"normal spawn is grounded")
	expect(scene.fleet.cars.size()==15,"all original drivable models are available")
	for car: SandboxVehicle in scene.fleet.cars:
		expect(not road_floor(Vector2(car.position.x,car.position.z),car.position.y).is_empty(),
			"parking connects to solid ground for "+str(car.name))
	var missing := 0
	var in_water := 0
	for route: PackedVector2Array in land.road_segments:
		for i in range(0,route.size(),4):
			var p := route[i]
			var hit := road_floor(p,land.road_height(p,12)+.11)
			missing += int(hit.is_empty())
			in_water += int(not hit.is_empty() and hit.position.y<land.SEA_LEVEL)
	print("METRIC roadway sample gaps=",missing," below sea level=",in_water)
	expect(missing==0 and in_water==0,"sampled road surface is continuous above coastal water")
	for z in [345,855]:
		var crossing := Vector2(land.canal_x(z),z)
		var hit := road_floor(crossing,1.57)
		expect(not hit.is_empty() and hit.position.y>1.36,"solid deck over the canal at "+str(z))
	var car: SandboxVehicle = scene.fleet.cars[0]
	scene.hero.reset_at(car.to_global(Vector3(car.span.x*.5+.62,.025,.22)))
	await frames(8)
	scene.control.push(&"vehicle")
	await frames(18)
	expect(scene.fleet.transfer!=null and scene.hero.visible and not car.controlled,"visible boarding transition starts beside the parked car")
	await frames(35)
	expect(scene.fleet.active==car and scene.camera.target==car,"fleet hands controls and camera to the car")
	if scene.fleet.active==car:
		var avenue: PackedVector2Array = land.smooth_route([Vector2(-1104,-378.6),Vector2(-1125,-375),Vector2(-1180,-375),Vector2(-1223,-375)],false)
		expect(await drive(car,avenue),"drive from spawn along a downtown avenue")
		scene.control.vehicle_brake = true
		await frames(140)
		scene.control.vehicle_brake = false
		scene.control.push(&"vehicle")
		await frames(18)
		expect(scene.fleet.transfer!=null and scene.hero.visible and not car.controlled,"visible exit transition starts")
		await frames(38)
		expect(scene.fleet.active==null and scene.hero.is_on_floor(),"exit ends on solid ground")
	var route: PackedVector2Array = land.smooth_route([Vector2(-320,345),Vector2(-252,345),Vector2(36,345),Vector2(170,345),Vector2(480,315),Vector2(790,300),Vector2(1100,375),Vector2(1440,500)],false)
	var start := route[0]
	var dir := start.direction_to(route[1])
	car.park_at(Vector3(start.x,land.road_height(start,12)+.13,start.y),atan2(dir.x,dir.y))
	scene.fleet.enter(car)
	expect(await drive(car,route),"drive through a canal crossing from valley to the coastal city")
	scene.fleet.leave_to(scene.home)
	var shore := route[-1]
	var backward := shore.direction_to(route[-2])
	car.park_at(Vector3(shore.x,land.road_height(shore,12)+.13,shore.y),atan2(backward.x,backward.y))
	scene.fleet.enter(car)
	route.reverse()
	expect(await drive(car,route),"drive the coastal city to valley route in the opposite direction")
	scene.fleet.leave_to(scene.home)
	expect(await walk(land.at(Vector2(-237,-926))+Vector3.UP*.2,Vector2(-237,-964),1600),"descend to the beach through the public stairs")
	expect(await walk(land.at(Vector2(-237,-965))+Vector3.UP*.2,Vector2(-237,-926),1600),"return from the beach on the public stairs")
	expect(await walk(land.at(Vector2(1115,-366))+Vector3.UP*.23,Vector2(1370,-366),7200),"cross the forest bridge and its ramps on foot")
	expect(await walk(land.at(Vector2(1370,-366))+Vector3.UP*.23,Vector2(1115,-366),7200),"return across the forest bridge on foot")
	if land.has_method("civic_street"):
		var north: PackedVector2Array = land.road_segments[0]
		var port_end := north.slice(0,find_route_index(north,Vector2(-1240,-645))+1)
		port_end.reverse()
		expect(await drive_section(car,port_end),"drive from the downtown junction to the port")
		var base_approach := north.slice(find_route_index(north,Vector2(-60,-875)),find_route_index(north,Vector2(630,-460))+1)
		expect(await drive_section(car,base_approach),"drive from the lido junction to the airfield access")
		expect(await walk(Vector3(-1202,1.64,-322),Vector2(-1187,-322),1100),"walk across the furnished civic square")
		expect(await walk(Vector3(-450,1.57,608),Vector2(-450,578),1600),"pass through the service alley beside the white van")
		expect(await walk(Vector3(1109,1.59,-281),Vector2(1154,-281),1800),"reach the original-scale waterfall bridge from the regional path")
	var file := FileAccess.open("user://unhinged_region_inventory.json",FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(land.inventory,"\t"))
		print("INVENTORY ",ProjectSettings.globalize_path("user://unhinged_region_inventory.json"))
	quit(1 if failures>0 else 0)
