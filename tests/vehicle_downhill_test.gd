extends SceneTree

func _initialize() -> void:
	call_deferred(&"run")

func run() -> void:
	change_scene_to_file("res://scenes/island/unhinged.tscn")
	await scene_changed
	var scene := current_scene
	scene.settings.sound = false
	var land: Node = scene.island
	var route: PackedVector2Array = land.road_segments[1]
	var chosen := PackedVector2Array()
	for i in range(0,route.size()-8):
		var a := route[i]
		var b := route[i+8]
		if not Rect2(-1370,500,330,225).has_point((a+b)*.5):
			continue
		var length := a.distance_to(b)
		if length<18.0 or route[i+4].distance_to(Geometry2D.get_closest_point_to_segment(route[i+4],a,b))>.40:
			continue
		var drop: float = land.road_height(a,12.2)-land.road_height(b,12.2)
		if absf(drop)/length>.12 and absf(drop)/length<.28:
			chosen = PackedVector2Array([a,b] if drop>0 else [b,a])
			break
	if chosen.is_empty():
		print("FAIL no real regional downhill segment")
		quit(1)
		return
	var start := chosen[0]
	var heading := start.direction_to(chosen[1])
	var car: SandboxVehicle = scene.fleet.cars[0]
	car.park_at(Vector3(start.x,land.road_height(start,12.2)+.32,start.y),atan2(heading.x,heading.y))
	scene.fleet.enter(car)
	for i in 25:
		await physics_frame
	var before := car.global_position
	var airborne := 0
	var nose_down := 0.0
	var ticks := 0
	while ticks<150 and Vector2(car.position.x-before.x,car.position.z-before.z).length()<11.0:
		scene.control.stick = Vector2(0,-.8)
		await physics_frame
		ticks += 1
		nose_down = maxf(nose_down,car.visual.rotation.x)
		airborne += int(not car.is_on_floor())
	var after := car.global_position
	scene.control.stick = Vector2.ZERO
	scene.control.vehicle_brake = true
	for i in 85:
		await physics_frame
	var passed := before.distance_to(after)>9.0 and before.y-after.y>.65 and airborne<maxi(4,floori(ticks*.10)) and nose_down>.035 and absf(car.speed)<.35
	print(("PASS " if passed else "FAIL ")+"regional descent: contact, pitch and brake; distance %.2f drop %.2f air %d / %d pitch %.3f brake speed %.3f" % [before.distance_to(after),before.y-after.y,airborne,ticks,nose_down,car.speed])
	quit(0 if passed else 1)
