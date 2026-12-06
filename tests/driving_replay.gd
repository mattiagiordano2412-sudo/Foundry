extends "res://tests/vehicle_downhill_test.gd"
## Repeat using -- --capture /tmp/output for identical camera samples.

const CARS := [5,0,10,14]
var track: Node
var camera: Camera3D
var output := ""
var samples_only := false
var failures := 0

func wait_ticks(n: int) -> void:
	for i in n:
		await physics_frame

func touch(point: Vector2, id: int, down: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.position = point
	e.index = id
	e.pressed = down
	root.push_input(e,true)

func sample(car: SandboxVehicle, phase: String) -> void:
	if output.is_empty():
		return
	camera.position = car.global_position+Vector3(4.5,2.2,-4.5).rotated(Vector3.UP,car.rotation.y)
	camera.look_at(car.global_position+Vector3.UP*.65)
	RenderingServer.render_loop_enabled = true
	await RenderingServer.frame_post_draw
	RenderingServer.render_loop_enabled = not samples_only
	var result := root.get_texture().get_image().save_png(output.path_join(car.vehicle_id+"-"+phase+".png"))
	if result!=OK:
		quit(1)

func drive_frame(car: SandboxVehicle,index: int) -> void:
	if samples_only or output.is_empty() or car.vehicle_id!="sport_coupe" or index%6!=0:
		return
	camera.position = car.global_position+Vector3(4.5,2.2,-4.5).rotated(Vector3.UP,car.rotation.y)
	camera.look_at(car.global_position+Vector3.UP*.65)
	RenderingServer.force_draw()
	root.get_texture().get_image().save_jpg(output.path_join("discesa").path_join("%03d.jpg" % (index/6)),.87)

func ground_box(center: Vector3, size: Vector3, tone: Color) -> void:
	var body := StaticBody3D.new()
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collision.shape = shape
	body.add_child(collision)
	var visual := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	visual.mesh = mesh
	var material := StandardMaterial3D.new()
	material.albedo_color = tone
	visual.material_override = material
	body.add_child(visual)
	track.add_child(body)
	body.position = center

func run() -> void:
	var args := OS.get_cmdline_user_args()
	samples_only = "--samples-only" in args
	var capture := args.find("--capture")
	if capture>=0 and capture+1<args.size():
		output = args[capture+1]
		DirAccess.make_dir_recursive_absolute(output.path_join("discesa"))
		if samples_only:
			RenderingServer.render_loop_enabled = false
	root.size = Vector2i(640,360) if not output.is_empty() else Vector2i(844,390)
	root.content_scale_size = Vector2i(1280,720)
	change_scene_to_file("res://scenes/island/unhinged.tscn")
	await scene_changed
	track = current_scene
	track.settings.sound = false
	track.hud.desktop = false
	if not output.is_empty():
		camera = Camera3D.new()
		track.add_child(camera)
		camera.make_current()
	var segment := downhill_road(track.island,.20)
	if segment.is_empty():
		printerr("No sustained paved descent on the actual island")
		quit(1)
		return
	var origin := Vector3(segment[0].x,track.island.road_height(segment[0],12.2)+.32,segment[0].y)
	var heading := segment[0].direction_to(segment[1])
	var yaw := atan2(heading.x,heading.y)
	print("ASPHALT DESCENT ",segment)
	ground_box(Vector3(2120,10,25),Vector3(26,1,80),Color("#5b5855"))
	ground_box(Vector3(2120,10.06,54),Vector3(12,1.12,15),Color("#92937f"))
	track.fleet.surface_map.record_lane(PackedVector2Array([Vector2(2120,-15),Vector2(2120,47)]),14.0)
	for index in CARS:
		var car: SandboxVehicle = track.fleet.cars[index]
		var parking := car.spawn_pose
		await descent(car,origin,yaw)
		await flat_track(car)
		car.park_at(parking.origin,parking.basis.get_euler().y)
	print(("PASS " if failures==0 else "FAIL "),"four-vehicle handling replay; failing sections: ",failures)
	quit(int(failures>0))

func spawn_car(car: SandboxVehicle, at: Vector3, yaw: float) -> void:
	car.park_at(at,yaw)
	track.fleet.enter(car)
	await wait_ticks(26)
	if camera:
		camera.make_current()

func descent(car: SandboxVehicle, at: Vector3, yaw: float) -> void:
	await spawn_car(car,at,yaw)
	var brake: Vector2 = track.hud.buttons[&"vehicle_brake"][0]
	var joy: Vector2 = track.hud.joy_home
	touch(brake,2,true)
	await wait_ticks(22)
	var start := car.position
	touch(brake,2,false)
	await wait_ticks(72)
	var coast := (car.position-start).dot(Vector3(sin(yaw),0,cos(yaw)))
	touch(joy+Vector2(0,-54),1,true)
	var air := 0
	for tick in 78:
		await physics_frame
		air += int(not car.is_on_floor())
		drive_frame(car,tick)
	await sample(car,"01-discesa")
	var moving := car.position
	var speed_before := car.speed
	touch(brake,2,true)
	for tick in 96:
		await physics_frame
		drive_frame(car,tick+78)
	await sample(car,"02-frenata")
	var stopped := car.position
	await wait_ticks(36)
	var creep := car.position.distance_to(stopped)
	print("%s slope coast=%.3f speed=%.2f stop=%.2fm air=%d hold=%.3f final=%.3f" % [car.vehicle_id,coast,speed_before,stopped.distance_to(moving),air,creep,car.speed])
	failures += int(coast<.06 or speed_before<1.6 or air>7 or creep>.09 or absf(car.speed)>.18)
	touch(brake,2,false)
	touch(joy,1,false)
	track.fleet.leave_to(track.home)

func flat_track(car: SandboxVehicle) -> void:
	await spawn_car(car,Vector3(2120,10.55,20),0.0)
	var joy: Vector2 = track.hud.joy_home
	var brake: Vector2 = track.hud.buttons[&"vehicle_brake"][0]
	touch(joy+Vector2(0,-54),1,true)
	await wait_ticks(74)
	var asphalt_speed := car.speed
	var angle := car.rotation.y
	var drag := InputEventScreenDrag.new()
	drag.index = 1
	drag.position = joy+Vector2(47,-32)
	root.push_input(drag,true)
	await wait_ticks(30)
	var turn := absf(angle_difference(angle,car.rotation.y))
	touch(brake,2,true)
	await wait_ticks(60)
	var flat_brake := absf(car.speed)
	touch(brake,2,false)
	touch(joy,1,false)
	track.fleet.leave_to(track.home)
	await spawn_car(car,Vector3(2120,10.55,41),0.0)
	touch(joy+Vector2(0,-54),1,true)
	var curb := false
	var dirt := false
	for i in 190:
		await physics_frame
		curb = curb or (car.position.z>49.0 and car.position.y>10.59)
		dirt = dirt or car.dirt
	print("%s flat speed=%.2f turn=%.3f brake=%.3f | curb=%s dirt=%s position=%s" % [car.vehicle_id,asphalt_speed,turn,flat_brake,curb,dirt,car.position])
	failures += int(asphalt_speed<1.5 or turn<.10 or flat_brake>.18 or not curb or not dirt)
	touch(joy,1,false)
	track.fleet.leave_to(track.home)
