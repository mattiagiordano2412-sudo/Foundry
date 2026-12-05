extends "res://tests/unhinged_region_test.gd"

const STOPS := ["Galleria del Mercato","Belvedere delle Terrazze","Atrio del Molo Ovest"]

func run() -> void:
	change_scene_to_file("res://scenes/island/unhinged.tscn")
	await scene_changed
	scene = current_scene
	if not is_instance_valid(scene) or not is_instance_valid(scene.get("island")):
		expect(false,"the playable island scene opens")
		quit(1)
		return
	scene.settings.sound = false
	scene.control.desktop = false
	await frames(24)
	var land := scene.island as Node3D
	var road: PackedVector2Array = land.west_car_route
	var pavement: PackedVector2Array = land.west_walk_route
	var links: Dictionary = land.west_alternatives
	var evidence_path := OS.get_environment("FOUNDRY_WEST_ROUTE_JSON")
	if not evidence_path.is_empty():
		export_routes(evidence_path,land)
	var road_metres := network_length([road])
	var walk_metres := network_length([pavement])
	print("WEST roads=%.1fm walk=%.1fm hill_rise=%.1fm" %
		[road_metres,walk_metres,land.ground(pavement[-1])-land.ground(pavement[0])])
	expect(road_metres>1200.0 and walk_metres>1100.0,"west routes link the port, Downtown and hills")
	expect(scene.fleet.cars.size()==30,"retained fleet is available")
	var hero := scene.hero as SandboxHero
	if not "--west-walk-only" in OS.get_cmdline_user_args():
		expect(await drive_from_start(road),"uninterrupted drive through the three western districts")
		expect(await drive_from_start(links.bypass),"drive the retained western avenue as an alternative")
	var first := pavement[0]
	var hit := road_floor(first,land.road_height(first,10)+.12)
	hero.reset_at(hit.position+Vector3.UP*.04)
	await frames(10)
	expect(await walk_west(pavement),"uninterrupted walk through the three western districts")
	for key in [&"downtown_walk",&"hill_walk"]:
		var cut: PackedVector2Array = links[key]
		var point := cut[0]
		var foot := road_floor(point,land.road_height(point,10)+.15)
		hero.reset_at(foot.position+Vector3.UP*.04)
		await frames(10)
		expect(await walk_west(cut),"walk the alternative "+String(key))
	if is_instance_valid(scene.civilians):
		await check_public_stops()
	unload_current_scene()
	await frames(6)
	quit(1 if failures else 0)

func drive_from_start(route: PackedVector2Array) -> bool:
	var car: SandboxVehicle = scene.fleet.cars[0]
	var start := route[0]
	var tangent := start.direction_to(route[1])
	var floor := road_floor(start,scene.island.road_height(start,10)+.14)
	if floor.is_empty():
		return false
	car.park_at(Vector3(start.x,floor.position.y+.04,start.y),atan2(tangent.x,tangent.y))
	scene.fleet.enter(car)
	await frames(9)
	var finished := await drive_west(car,route)
	scene.fleet.leave_to(scene.home)
	return finished

func export_routes(path: String,land: Node3D) -> void:
	var routes := {"drive":land.west_car_route,"walk":land.west_walk_route}
	routes.merge(land.west_alternatives)
	for key in routes:
		routes[key] = Array(routes[key]).map(func(p: Vector2) -> Array: return [p.x,p.y])
	var output := FileAccess.open(path,FileAccess.WRITE)
	if output:
		output.store_string(JSON.stringify(routes))

func check_public_stops() -> void:
	var population: Node = scene.civilians
	var visits: Dictionary = population.all_activity_sites
	var walkers := preload("res://scripts/civilians/routes.gd").new()
	walkers.setup(scene.get_world_3d().direct_space_state,scene.island,[])
	for title in STOPS:
		if not visits.has(title):
			expect(false,"civilian routines include "+title)
			continue
		var place: Dictionary = visits[title]
		var line: PackedVector2Array=place.route
		var clear := true
		var last := walkers.floor_at(line[0])
		for i in range(1,11):
			var foot := walkers.floor_at(line[0].lerp(line[1],i*.1))
			clear = walkers.usable(last,foot) and clear
			last = foot
		expect(clear,"civilian route has grounded, unobstructed space at "+title)

func drive_west(car: SandboxVehicle,route: PackedVector2Array) -> bool:
	var next := 1
	var stalled := 0
	var metres := 0.0
	for tick in 22000:
		var point := Vector2(car.position.x,car.position.z)
		while next<route.size() and point.distance_to(route[next])<3.6:
			next += 1
		if next>=route.size():
			print("WEST drive travelled %.1fm in %.1fs" % [metres,tick/60.0])
			scene.control.stick = Vector2.ZERO
			scene.control.vehicle_brake = false
			return true
		var goal := route[next]
		var heading := point.direction_to(goal)
		var heading_error := angle_difference(car.rotation.y,atan2(heading.x,heading.y))
		var steering := -heading_error*2.7
		var immediate := route[next-1].direction_to(route[next])
		var following := route[mini(next+3,route.size()-1)]
		var later := route[mini(next+6,route.size()-1)]
		var bend := maxf(absf(immediate.angle_to(goal.direction_to(following))),
			absf(immediate.angle_to(following.direction_to(later))))
		var target := 15.5-11.0*clampf(absf(heading_error)*.73+bend*1.12,0.0,1.0)
		var gas := clampf((target-car.speed)*.27,0.0,1.0)
		scene.control.stick = Vector2(clampf(steering,-1.0,1.0),-gas)
		scene.control.vehicle_brake = car.speed>target+2.6
		if tick%1700==0:
			print("WEST drive progress ",tick," at ",point," next ",next," goal ",goal," yaw ",car.rotation.y," speed ",car.speed)
		stalled = stalled+1 if car.speed<.16 else 0
		if stalled>96 or point.distance_to(goal)>20.0 or car.position.y<-.4:
			print("WEST drive blocked at ",car.position," goal ",goal," index ",next)
			for i in car.get_slide_collision_count():
				var hit := car.get_slide_collision(i)
				print(hit.get_collider().get_path()," contact ",hit.get_position())
			break
		await physics_frame
		metres += point.distance_to(Vector2(car.position.x,car.position.z))
	scene.control.stick = Vector2.ZERO
	scene.control.vehicle_brake = false
	return false

func walk_west(route: PackedVector2Array) -> bool:
	var hero := scene.hero as SandboxHero
	var next := 1
	var stalled := 0
	var metres := 0.0
	scene.control.touch_running = true
	for tick in 29200:
		var point := Vector2(hero.position.x,hero.position.z)
		while next<route.size() and point.distance_to(route[next])<.84:
			next += 1
		if next>=route.size():
			scene.control.stick = Vector2.ZERO
			scene.control.touch_running = false
			print("WEST walk travelled %.1fm in %.1fs" % [metres,tick/60.0])
			return hero.is_on_floor()
		var goal := route[next]
		var delta := Vector3(goal.x-point.x,0,goal.y-point.y).rotated(Vector3.UP,-scene.camera.yaw)
		scene.control.stick = -Vector2(delta.x,delta.z).limit_length()
		if tick%4800==0:
			print("WEST walk progress ",tick," at ",point," next ",next)
		stalled = stalled+1 if hero.get_real_velocity().length()<.19 else 0
		if stalled>95 or hero.position.y<-.42:
			print("WEST walk blocked at ",hero.position," goal ",goal," index ",next)
			for i in hero.get_slide_collision_count():
				var hit := hero.get_slide_collision(i)
				print(hit.get_collider().get_path()," contact ",hit.get_position())
			break
		await physics_frame
		metres += point.distance_to(Vector2(hero.position.x,hero.position.z))
	scene.control.stick = Vector2.ZERO
	scene.control.touch_running = false
	return false
