extends SceneTree

var town: Node
var failures := 0

func _initialize() -> void:
	call_deferred(&"run")

func frames(count: int) -> void:
	for frame in count:
		await physics_frame

func check(condition: bool, label: String) -> void:
	print(("PASS " if condition else "FAIL ")+label)
	if not condition:
		failures += 1

func touch(position: Vector2, pointer: int, down: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = pointer
	event.position = position
	event.pressed = down
	root.push_input(event,true)

func drag(position: Vector2, pointer: int) -> void:
	var event := InputEventScreenDrag.new()
	event.index = pointer
	event.position = position
	root.push_input(event,true)

func approaches(car: SandboxVehicle) -> Array[Vector3]:
	var positions: Array[Vector3] = []
	var world := car.get_world_3d().direct_space_state
	for side in [-1,1]:
		var pos := car.to_global(Vector3(side*(car.span.x*.5+1.23),0,.22))
		var query := PhysicsRayQueryParameters3D.create(pos+Vector3.UP*.8,pos-Vector3.UP*.55,1,[car.get_rid()])
		var floor := world.intersect_ray(query)
		if floor.is_empty() or absf(floor.position.y-pos.y)>.36:
			continue
		var space := PhysicsShapeQueryParameters3D.new()
		var capsule := CapsuleShape3D.new()
		capsule.radius = .29
		capsule.height = 1.65
		space.shape = capsule
		space.transform.origin = floor.position+Vector3.UP*.88
		space.collision_mask = 1
		space.exclude = [town.hero.get_rid()]
		if world.intersect_shape(space,1).is_empty():
			positions.append(floor.position+Vector3.UP*.042)
	return positions

func walk_approach(car: SandboxVehicle) -> bool:
	for position in approaches(car):
		var route: PackedVector3Array = town.intelligence.route(town.home,position)
		var reaches_parking: bool = route.size()>=2 and route[0].distance_to(town.home)<1.2 and route[-1].distance_to(position)<2.0
		if not reaches_parking:
			print(car.vehicle_id," side approach outside navigable area at ",position," (",route.size()," waypoints)")
			continue
		# The AI mesh erodes its borders for clearance. Walk the final metres
		# with the real character collider instead of relying on its endpoint.
		town.hero.reset_at(route[-1]+Vector3.UP*.04)
		await frames(9)
		for frame in 75:
			var offset: Vector3 = position-town.hero.position
			if Vector2(offset.x,offset.z).length()<.24:
				break
			var camera_relative := offset.rotated(Vector3.UP,-town.camera.yaw)
			town.control.stick = -Vector2(camera_relative.x,camera_relative.z).limit_length()
			await physics_frame
		town.control.stick = Vector2.ZERO
		await frames(8)
		var visible_button: bool = town.hud.buttons.has(&"vehicle")
		var nearest: SandboxVehicle = town.fleet.nearest_car()
		if nearest==car and visible_button:
			print(car.vehicle_id," reached from spawn via ",route.size()," navmesh waypoints, with final approach on foot")
			return true
		print(car.vehicle_id," door unavailable at ",town.hero.position," (goal ",position,", nearest ",nearest,", button ",visible_button,")")
	return false

func run() -> void:
	root.size = Vector2i(1280,720)
	change_scene_to_file("res://scenes/hood/pine_creek_hood.tscn")
	await scene_changed
	town = current_scene
	town.settings.sound = false
	town.control.desktop = false
	town.hud.desktop = false
	town.hud.layout()
	await frames(14)
	var navigation: RID = town.get_world_3d().navigation_map
	# The initial empty iteration can precede the region's asynchronous bake.
	var home_on_mesh := false
	for frame in 200:
		home_on_mesh = NavigationServer3D.map_get_closest_point_owner(navigation,town.home).is_valid()
		if home_on_mesh:
			break
		OS.delay_msec(10)
		await physics_frame
	check(town.intelligence.navigation_ready and home_on_mesh,"navigation synchronized before checking routes")
	var fleet: Node = town.fleet
	check(fleet.cars.size()==15,"15 vehicles in the playable map")
	for car: SandboxVehicle in fleet.cars:
		check(car.wheels.size()==(2 if car.is_bike else 4),car.vehicle_id+" correct wheel pivots")
		check(not car.effects.outlets.is_empty() and not car.brake_lenses.is_empty(),
			car.vehicle_id+" imported exhaust outlet and active brake lens")
		var walkable := await walk_approach(car)
		check(walkable,car.vehicle_id+" walkable route from player spawn to a clear door")
		if not walkable:
			continue
		var position: Vector3 = town.hero.position
		var start_button: Vector2 = town.hud.buttons[&"vehicle"][0]
		touch(start_button,4,true)
		await frames(5)
		touch(start_button,4,false)
		await frames(43)
		if fleet.active!=car:
			check(false,car.vehicle_id+" touch enter")
			continue
		var joy: Vector2 = town.hud.joy_home
		var start := car.position
		var initial_spin := car.wheel_spin[0].rotation.x
		touch(joy,5,true)
		drag(joy+Vector2(12,-54),5)
		await frames(28)
		check(absf(car.speed)>.37 and start.distance_to(car.position)>.12,car.vehicle_id+" touch throttle and steering")
		var wheel_turned := absf(angle_difference(initial_spin,car.wheel_spin[0].rotation.x))>.14
		var steered := car.fork!=null and not car.fork.basis.is_equal_approx(Basis.IDENTITY) if car.is_bike else absf(car.steer)>.02
		check(wheel_turned and steered,car.vehicle_id+" wheel rotation and steering rig")
		for frame in 60:
			car.effects.step_exhaust(1.0/60.0,0.0,1.0,false,false,true)
		var puffs := car.effects.puffs.size()
		if not car.effects.outlets.is_empty():
			var puff: Variant = car.effects.puffs.back() if puffs>0 else null
			var outlet_distance := INF
			if puff!=null:
				for port in car.effects.outlets:
					outlet_distance = minf(outlet_distance,port.global_position.distance_to(puff.point))
			check(puffs>0 and outlet_distance<.12,car.vehicle_id+" throttle emits at modeled tailpipe")

		var brake: Vector2 = town.hud.buttons[&"vehicle_brake"][0]
		touch(brake,6,true)
		await frames(35)
		check(absf(car.speed)<.25,car.vehicle_id+" touch brake")
		if not car.brake_lenses.is_empty():
			check(car.brake_lenses[0].emission_energy_multiplier>1.0,car.vehicle_id+" lamps illuminate under braking")
		touch(brake,6,false)
		touch(joy,5,false)
		var leave: Vector2 = town.hud.buttons[&"vehicle"][0]
		touch(leave,7,true)
		await frames(5)
		touch(leave,7,false)
		await frames(39)
		check(fleet.active==null and town.hero.visible,car.vehicle_id+" touch exit to clear ground")
		if fleet.active:
			fleet.leave_to(position)
		car.transform = car.spawn_pose
	await frames(5)
	print("RESULT failures=%d" % failures)
	unload_current_scene()
	await process_frame
	quit(failures)
