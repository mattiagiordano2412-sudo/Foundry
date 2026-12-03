extends SceneTree

const SELECTED := [0,6,9,14]
const START := Vector2(-1.30,-43.0)
const POINTS := [Vector2(-1.30,-20.4),Vector2(-1.30,-14.5),
	Vector2(-.97,-12.61),Vector2(.01,-10.97),Vector2(1.71,-9.63),Vector2(3.83,-8.70),
	Vector2(6.9,-7.43),Vector2(12,-7.10),Vector2(20.3,-6.45),Vector2(27.5,-5.7)]
const TARGET_SPEED := [18.0,5.0,3.8,3.8,3.8,4.0,4.3,7.5,9.0,7.5]
var town: Node
var output := "/tmp/vehicle-comparison"
var record := false
var rear_angle := false
var serial := 0
var capture_every := 3
var only := ""
var capture_failures := 0

func _initialize() -> void:
	call_deferred(&"run")

func frames(count: int) -> void:
	for frame in count:
		await physics_frame

func shot(folder: String) -> void:
	if not record:
		return
	if rear_angle:
		frame_rear_three_quarters(town.fleet.active)
	RenderingServer.force_draw(false)
	var pixels := root.get_texture().get_image()
	if pixels.save_jpg(folder.path_join("shot-%05d.jpg"%serial),.88)!=OK:
		capture_failures += 1
	serial += 1

func frame_rear_three_quarters(car: SandboxVehicle) -> void:
	town.camera.look_idle = .85
	town.camera.yaw = car.rotation.y+.58

func run() -> void:
	for argument in OS.get_cmdline_user_args():
		if argument=="--record":
			record = true
		if argument=="--rear-angle":
			rear_angle = true
		if argument.begins_with("--output="):
			output = argument.trim_prefix("--output=")
		if argument.begins_with("--only="):
			only = argument.trim_prefix("--only=")
		if argument.begins_with("--capture-every="):
			capture_every = maxi(1,argument.trim_prefix("--capture-every=").to_int())
	change_scene_to_file("res://scenes/hood/pine_creek_hood.tscn")
	await scene_changed
	town = current_scene
	town.settings.sound = false
	if record:
		town.settings.low_power = true
		town.apply_power_mode()
		town.apply_town_render_profile()
	await frames(15)
	var errors := 0
	for index in SELECTED:
		var car: SandboxVehicle = town.fleet.cars[index]
		if not only.is_empty() and car.vehicle_id!=only:
			continue
		if not await run_course(car):
			errors += 1
	unload_current_scene()
	await process_frame
	quit(errors+capture_failures)

func run_course(car: SandboxVehicle) -> bool:
	var folder := output.path_join(car.vehicle_id)
	if record:
		DirAccess.make_dir_recursive_absolute(folder)
	serial = 0
	car.position = Vector3(START.x,.026,START.y)
	car.rotation.y = 0
	town.fleet.enter(car)
	town.camera.global_position = car.global_position+Vector3.UP*town.camera.target_height
	if rear_angle:
		town.camera.pitch = -.19
		town.camera.distance *= .86
		frame_rear_three_quarters(car)
	await frames(32)
	var ticks := 0
	var speed_start := 0.0
	var braking_start := Vector2.INF
	var brake_measured := false
	var braking_metres := 0.0
	var dirt_ticks := 0
	var peak_lean := 0.0
	var peak_slip := 0.0
	var stage := 0
	var max_deviation := 0.0
	for budget in 1350:
		var here := Vector2(car.position.x,car.position.z)
		var segment_start: Vector2 = START if stage==0 else POINTS[stage-1]
		var segment_end: Vector2 = POINTS[stage]
		var segment := segment_end-segment_start
		var progress := (here-segment_start).dot(segment)/segment.length_squared()
		if progress>=1.0 or here.distance_to(segment_end)<.34:
			stage += 1
			if stage==POINTS.size():
				break
			segment_start = segment_end
			segment_end = POINTS[stage]
			progress = 0.0
		var projection := segment_start.lerp(segment_end,clampf(progress,0.0,1.0))
		max_deviation = maxf(max_deviation,here.distance_to(projection))
		# Follow the same centerline across cars. Looking ahead starts the wheel
		# input before the axle reaches each curved section.
		var look_ahead := clampf(2.4+absf(car.speed)*.23,2.4,4.0)
		var aim := projection
		for i in range(stage,POINTS.size()):
			var vertex: Vector2 = POINTS[i]
			var edge := vertex-aim
			if edge.length()>look_ahead:
				aim += edge.normalized()*look_ahead
				break
			look_ahead -= edge.length()
			aim = vertex
		var direction := aim-here
		var desired := atan2(direction.x,direction.y)
		var error := angle_difference(car.rotation.y,desired)
		var limit: float = TARGET_SPEED[stage]
		var gas := clampf((limit-car.speed)*.68,0.0,1.0)
		var turn := clampf(-error*3.0,-.98,.98)
		town.control.stick = Vector2(turn,-gas).limit_length()
		town.control.vehicle_brake = car.speed>limit+.62
		if stage==1 and town.control.vehicle_brake and braking_start==Vector2.INF:
			braking_start = here
		if braking_start!=Vector2.INF and not brake_measured and car.speed<=5.7:
			braking_metres = here.distance_to(braking_start)
			brake_measured = true
		if record and ticks%capture_every==0:
			shot(folder)
		await physics_frame
		ticks += 1
		if ticks==120:
			speed_start = car.speed
		peak_lean = maxf(peak_lean,absf(car.lean))
		peak_slip = maxf(peak_slip,absf(car.get_real_velocity().dot(car.global_basis.x)))
		if car.dirt:
			dirt_ticks += 1
	var finish := stage==POINTS.size() and max_deviation<2.1
	if not finish:
		print("FAIL ",car.vehicle_id," section=",stage," position=",car.position," deviation=",max_deviation)
	town.control.stick = Vector2.ZERO
	town.control.vehicle_brake = true
	for i in 100:
		if record and i%capture_every==0:
			shot(folder)
		await physics_frame
	var stop := absf(car.speed)
	town.control.vehicle_brake = false
	print("COURSE %s %s %.2fs | speed at 2s %.2f m/s | brake section %.2f m | lean %.1f° | lateral %.2f m/s | dirt %.2fs | stop %.2f m/s | %d frames"%
		[car.vehicle_id,"PASS" if finish else "FAIL",ticks/60.0,speed_start,braking_metres,rad_to_deg(peak_lean),peak_slip,dirt_ticks/60.0,stop,serial])
	town.fleet.leave_to(town.home)
	car.transform = car.spawn_pose
	return finish and brake_measured and dirt_ticks>15 and stop<.3
