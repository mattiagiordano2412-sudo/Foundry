extends SceneTree

func _initialize() -> void:
	call_deferred(&"run")

func run() -> void:
	change_scene_to_file("res://scenes/island/unhinged.tscn")
	await scene_changed
	var scene := current_scene
	scene.settings.sound = false
	var land: Node = scene.island
	var chosen := downhill_road(land)
	var car: SandboxVehicle = scene.fleet.cars[0]
	if not chosen.is_empty():
		var start := chosen[0]
		var heading := start.direction_to(chosen[1])
		car.park_at(Vector3(start.x,land.road_height(start,12.2)+.32,start.y),atan2(heading.x,heading.y))
		print("Testing a paved descent from ",chosen[0]," to ",chosen[1])
	else:
		# Independent fixture if a future map revision has no long paved grade.
		var grade := StaticBody3D.new()
		grade.position = Vector3(2500,30,2500)
		grade.rotation.x = .18
		var collider := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = Vector3(24,1,65)
		collider.shape = shape
		grade.add_child(collider)
		scene.add_child(grade)
		car.park_at(Vector3(2500,31.0,2500),0.0)
		print("Testing a controlled 18 percent grade")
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
		nose_down = maxf(nose_down,car.terrain_pose.x)
		airborne += int(not car.is_on_floor())
	var after := car.global_position
	scene.control.stick = Vector2.ZERO
	scene.control.vehicle_brake = true
	for i in 85:
		await physics_frame
	var passed := before.distance_to(after)>9.0 and before.y-after.y>.50 and airborne<maxi(4,floori(ticks*.10)) and nose_down>.035 and absf(car.speed)<.35
	print(("PASS " if passed else "FAIL ")+"downhill steering: contact, pitch and brake; distance %.2f drop %.2f air %d / %d pitch %.3f brake speed %.3f" % [before.distance_to(after),before.y-after.y,airborne,ticks,nose_down,car.speed])
	quit(0 if passed else 1)

func downhill_road(land: Node) -> PackedVector2Array:
	var best := PackedVector2Array()
	var best_score := -INF
	for value in land.road_segments:
		var route: PackedVector2Array = value
		for i in range(0,route.size()-4,3):
			for offset in [6, 9, 12]:
				var j: int = i+offset
				if j>=route.size():
					break
				var a := route[i]
				var b := route[j]
				var length := a.distance_to(b)
				if length<18.0 or length>43.0:
					continue
				var middle := route[floori((i+j)*.5)]
				var bend := middle.distance_to(Geometry2D.get_closest_point_to_segment(middle,a,b))
				if bend>.7:
					continue
				var ha: float = land.road_height(a,12.2)
				var hb: float = land.road_height(b,12.2)
				var grade := absf(ha-hb)/length
				if grade<.065 or grade>.25 or minf(ha,hb)<4.0:
					continue
				var top := a if ha>hb else b
				var bottom := b if ha>hb else a
				var ahead := top+top.direction_to(bottom)*12.0
				var early_drop: float = maxf(ha,hb)-land.road_height(ahead,12.2)
				if early_drop<.92 or early_drop>3.0:
					continue
				var score := 1.0-absf(grade-.13)*5.0-bend*.42
				if score>best_score:
					best_score = score
					best = PackedVector2Array([top,bottom])
	return best
