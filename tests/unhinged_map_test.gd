extends SceneTree

var island: Node
var failures := 0

func _initialize() -> void:
	call_deferred(&"run")

func frames(count: int) -> void:
	for i in count:
		await physics_frame

func expect(value: bool, message: String) -> void:
	print(("PASS " if value else "FAIL ")+message)
	failures += int(not value)

func closest_ground(point: Vector2) -> Dictionary:
	return island.get_world_3d().direct_space_state.intersect_ray(
		PhysicsRayQueryParameters3D.create(Vector3(point.x,.8,point.y),Vector3(point.x,-.75,point.y),1))

func drive(car: SandboxVehicle, route: PackedVector2Array) -> bool:
	var next := 1
	var stalled := 0
	var max_error := 0.0
	for tick in 11900:
		var point := Vector2(car.position.x,car.position.z)
		while next<route.size() and point.distance_to(route[next])<5.4:
			next += 1
		if next>=route.size():
			island.control.stick = Vector2.ZERO
			print("Circuit: ",tick," physics ticks; max distance from segment ",snappedf(max_error,.01)," m")
			return true
		var goal := route[next]
		var error := point.distance_to(Geometry2D.get_closest_point_to_segment(point,route[next-1],goal))
		max_error = maxf(max_error,error)
		var heading := point.direction_to(goal)
		var steering := -angle_difference(car.rotation.y,atan2(heading.x,heading.y))*2.35
		var gas := clampf((10.2-car.speed)*.27,0.0,1.0)*lerpf(1.0,.62,clampf(absf(steering),0,1))
		island.control.stick = Vector2(clampf(steering,-.9,.9),-gas)
		stalled = stalled+1 if car.speed<.2 else 0
		if error>9.0 or stalled>115 or car.position.y < -.74:
			print("Driving stopped near ",point," heading to ",goal," at ",car.position,"; yaw ",car.rotation.y," speed ",car.speed," cross track ",error)
			break
		await physics_frame
	island.control.stick = Vector2.ZERO
	return false

func walk(start: Vector3, finish: Vector3, max_frames: int) -> bool:
	island.hero.reset_at(start)
	await frames(9)
	for tick in max_frames:
		var offset: Vector3 = finish-island.hero.position
		if Vector2(offset.x,offset.z).length()<.24:
			island.control.stick = Vector2.ZERO
			await frames(7)
			return absf(island.hero.position.y-finish.y)<.22 and island.hero.is_on_floor()
		var local := offset.rotated(Vector3.UP,-island.camera.yaw)
		island.control.stick = -Vector2(local.x,local.z).limit_length()
		await physics_frame
	island.control.stick = Vector2.ZERO
	print("Walking stopped at ",island.hero.position," going to ",finish)
	return false

func touch(at: Vector2, id: int, down: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.position = at
	event.index = id
	event.pressed = down
	root.push_input(event,true)

func mobile_controls() -> void:
	var car: SandboxVehicle = island.fleet.cars[10]
	car.park_at(Vector3(-104,.025,-34),PI)
	island.hero.reset_at(car.to_global(Vector3(car.span.x*.5+.62,.025,.22)))
	await frames(12)
	if not island.hud.buttons.has(&"vehicle"):
		expect(false,"touch boarding button is available at the parked car")
		return
	var board: Vector2 = island.hud.buttons[&"vehicle"][0]
	touch(board,0,true)
	touch(board,0,false)
	await frames(54)
	expect(island.fleet.active==car,"board with a screen tap using the existing touch HUD")
	if island.fleet.active!=car:
		return
	var stick: Vector2 = island.hud.joy_home-Vector2(0,51)
	var start: Vector3 = car.global_position
	touch(stick,0,true)
	await frames(70)
	touch(stick,0,false)
	expect(start.distance_to(car.global_position)>.85 and car.speed>1.0,"drive from the virtual touch joystick")
	var brake: Vector2 = island.hud.buttons[&"vehicle_brake"][0]
	touch(brake,1,true)
	await frames(92)
	touch(brake,1,false)
	expect(absf(car.speed)<.48,"brake from the touch HUD")
	var exit: Vector2 = island.hud.buttons[&"vehicle"][0]
	touch(exit,0,true)
	touch(exit,0,false)
	await frames(58)
	expect(island.fleet.active==null and island.hero.is_on_floor(),"exit on foot using the touch control")

func run() -> void:
	# The coordinates in this regression test describe the original compact island.
	island = load("res://scenes/island/unhinged_compact.tscn").instantiate()
	root.add_child(island)
	current_scene = island
	island.settings.sound = false
	await frames(20)
	if not island.fleet or island.fleet.cars.size()!=15:
		expect(false,"scene starts with the existing 15 vehicles")
		quit(1)
		return
	expect(island.hero.is_on_floor(),"scene starts on solid ground with the existing 15 vehicles")
	if island.island.detailed:
		var coverage: Array[int] = island.island.dressed_routes
		expect(coverage.size()==island.island.road_segments.size() and coverage.min()>0,
			"roadside furniture reaches the circuit and every connector")
		print("Roadside clusters by route: ",coverage,"; furniture: ",island.island.roadside_placements)
	var clear := true
	for car: SandboxVehicle in island.fleet.cars:
		var floor := closest_ground(Vector2(car.position.x,car.position.z))
		clear = clear and not floor.is_empty() and absf(floor.position.y-car.position.y)<.22
	expect(clear,"all 15 parking positions rest on the ground")
	var car: SandboxVehicle = island.fleet.cars[10]
	island.hero.reset_at(car.to_global(Vector3(car.span.x*.5+.62,.025,.22)))
	await frames(8)
	var boarding_origin: Vector3 = island.hero.global_position
	island.control.push(&"vehicle")
	await frames(17)
	expect(island.fleet.transfer!=null and island.hero.visible and not car.controlled
		and boarding_origin.distance_to(island.hero.global_position)>.07,"boarding moves the visible player before handing over the controls")
	await frames(35)
	expect(island.fleet.active==car and island.camera.target==car,"interact at the door to enter the original sports coupe")
	if island.fleet.active==car:
		var specs: Array = [Vector2(-104,-34),Vector2(-101,-67),Vector2(-100,-108),Vector2(-91,-120)]
		var perimeter: Array = island.island.LOOP
		for i in range(3,perimeter.size()):
			specs.append(perimeter[i])
		for i in 3:
			specs.append(perimeter[i])
		specs.append(Vector2(-93,-122))
		var perimeter_ok := await drive(car,island.island.smooth_route(specs,false))
		expect(perimeter_ok,"drive from the city and complete the island circuit without teleporting")
		if perimeter_ok:
			var inland := [Vector2(-94,-122),Vector2(-62,-122),Vector2(-9,-121),Vector2(18,-119),
				Vector2(31,-114),Vector2(34,-101),Vector2(34,-82),Vector2(35,-51),Vector2(34,-17),
				Vector2(38,13),Vector2(45,24),Vector2(66,25),Vector2(77,32),Vector2(77,53),Vector2(69,78),
				Vector2(67,94),Vector2(67,110),Vector2(68,125),Vector2(72,136)]
			expect(await drive(car,island.island.smooth_route(inland,false)),"drive the inland junctions past the airfield and forest to Piccola Città")
		island.control.vehicle_brake = true
		await frames(120)
		island.control.vehicle_brake = false
		island.control.push(&"vehicle")
		await frames(22)
		expect(island.fleet.transfer!=null and island.hero.visible and not car.controlled
			and island.hero.collision_layer==0,"exit animates the visible player while the vehicle is stopped")
		await frames(27)
		expect(island.fleet.active==null and island.camera.target==island.hero,"brake and exit on solid ground")
		if island.fleet.active:
			island.fleet.leave_to(island.home)
	car.park_at(Vector3(-154.5,.03,24),PI*.5)
	island.fleet.enter(car)
	var cross_island := [Vector2(-154.5,24),Vector2(-119,23),Vector2(-100,23),Vector2(-82,23),Vector2(-44,21),
		Vector2(0,22),Vector2(40,26),Vector2(83,26),Vector2(117,25),Vector2(140,25)]
	expect(await drive(car,island.island.smooth_route(cross_island,false)),"drive the central connection between the west side and the forest")
	island.fleet.leave_to(island.home)
	for route in [
		[Vector2(-100,-33),Vector2(-100,-18),Vector2(-101,23),Vector2(-98,56),Vector2(-100,101),Vector2(-116,131)],
		[Vector2(-99,94),Vector2(-65,91),Vector2(-38,84),Vector2(11,75),Vector2(67,93),Vector2(126,103)],
		[Vector2(8,106),Vector2(11,75),Vector2(21,51),Vector2(41,26)]]:
		var start: Vector2 = route[0]
		var heading: Vector2 = start.direction_to(route[1])
		car.park_at(Vector3(start.x,.04,start.y),atan2(heading.x,heading.y))
		island.fleet.enter(car)
		expect(await drive(car,island.island.smooth_route(route,false)),"drive remaining southern connector from %s" % start)
		island.fleet.leave_to(island.home)
	var van: SandboxVehicle = island.fleet.cars[12]
	island.hero.reset_at(van.to_global(Vector3(van.span.x*.5+.62,.025,.22)))
	await frames(8)
	island.control.push(&"vehicle")
	await frames(52)
	var entered_van: bool = island.fleet.active==van
	expect(entered_van,"the dockside delivery van can be entered")
	if entered_van:
		var departure := [Vector2(-175.55,-95.7),Vector2(-175.5,-99.1),Vector2(-171.2,-101.1),
			Vector2(-166.2,-100.8),Vector2(-161.1,-100.4),Vector2(-153,-96.8)]
		expect(await drive(van,island.island.smooth_route(departure,false)),"drive from the dock to the perimeter junction")
		island.fleet.leave_to(island.home)
		# Start a separate trip on the perimeter to exercise the uphill ramp too.
		van.park_at(Vector3(-154.0,.03,-100.47),-PI*.5)
		island.fleet.enter(van)
		var arrival := [Vector2(-154,-100.47),Vector2(-163,-100.7),Vector2(-169,-101.0),Vector2(-175.8,-100.4),Vector2(-178,-99.3)]
		expect(await drive(van,island.island.smooth_route(arrival,false)),"drive from the perimeter back into the port")
		island.fleet.leave_to(island.home)
	expect(await walk(Vector3(-13,.12,-126.5),Vector3(-13,-1.47,-140.0),450),"walk from promenade down the beach stairs")
	expect(await walk(Vector3(-13,-1.47,-140),Vector3(-13,.08,-126.5),450),"walk uphill from beach to promenade")
	expect(await walk(Vector3(78,.04,1),Vector3(126,.035,1),1350),"cross the forest bridge on foot")
	expect(await walk(Vector3(-108.5,.04,-28),Vector3(-105.4,.04,-28),180),"walk across the city sidewalk")
	expect(await walk(Vector3(-88,.11,-61.8),Vector3(-88,.09,-50.2),590),"walk from the shopfront across the plaza to the fountain perimeter")
	expect(await walk(Vector3(-115.2,.08,83),Vector3(-115.2,.08,55.8),960),"walk through the alley gate and alongside the white van")
	if island.mobile_profile:
		await mobile_controls()
	quit(1 if failures>0 else 0)
