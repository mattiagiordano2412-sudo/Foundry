extends SceneTree

# Run against the saved pre-revision checkout with --baseline. The common circuit
# uses the same starting point, existing Pine Creek stops and normal walking speed.
const HOME := Vector2(1,-36)
const PINE := [Vector2(1,-25),Vector2(8.7,-25),Vector2(7.5,-22.3),Vector2(7.5,-15),
	Vector2(8,-12.35),Vector2(0,-12.35),Vector2(-12.9,-12.35),Vector2(-17.7,-12.2),
	Vector2(-19.9,-14.5),Vector2(-20.6,-17.7),Vector2(-23.6,-21),Vector2(-27.9,-15),
	Vector2(-30.8,-7),Vector2(-29.7,2),Vector2(-27.1,10.2),Vector2(-25,18.1),Vector2(-20,25),
	Vector2(-14,28),Vector2(-8.8,29.8),Vector2(0,30)]
const LAKE := [Vector2(1,25.6),Vector2(13,25.6),Vector2(28,24.2),Vector2(42,24.5),
	Vector2(52,26.8),Vector2(63,27),Vector2(71,23.2),Vector2(74.8,18.35),
	Vector2(70.9,18.3),Vector2(69.8,16.8),Vector2(70.9,18.3),Vector2(75.5,17.0),
	Vector2(76,11.0),Vector2(76,6.1),Vector2(72,.3),Vector2(63,-1.7),Vector2(53,-3.3),
	Vector2(46,-4.8),Vector2(35,-5.1),Vector2(25,-5.7),Vector2(17,-7),Vector2(4.0,-7.4),Vector2(1,-7.4)]
const LINK := [Vector2(0,-43),Vector2(0,-48),Vector2(0,-52),Vector2(-1,-57),Vector2(-4,-62),
	Vector2(-10,-67),Vector2(-16,-69.5),Vector2(-23,-70),Vector2(-39,-70),Vector2(-54,-70)]

var town: Node
var actor: SandboxHero
var camera: Camera3D
var output := "/tmp/hood-review"
var baseline := false
var video := false
var stills := false
var phone := false
var benchmark := false
var reduced := false
var heading_initialized := false
var travelled := 0.0
var ticks := 0
var saved_frames := 0
var frame_times := PackedFloat32Array()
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

func district(across: float, along: float) -> Vector2:
	return Vector2(-54-along,-70-across)

func place_camera(point: Vector2, yaw: float, pitch := -.025) -> void:
	camera.global_position = Vector3(point.x,1.58,point.y)
	camera.rotation = Vector3(pitch,PI+yaw,0)

func draw_frame(path: String, jpg: bool) -> void:
	var start := Time.get_ticks_usec()
	RenderingServer.force_draw(false)
	var image := root.get_texture().get_image()
	var elapsed := float(Time.get_ticks_usec()-start)*.001
	if image == null or image.is_empty():
		check(false,"viewport capture")
		return
	if jpg:
		frame_times.append(elapsed)
		if image.save_jpg(path,.88)!=OK:
			check(false,"video frame saved")
	elif image.save_png(path)!=OK:
		check(false,"screenshot saved "+path)

func walkthrough(label: String, targets: Array) -> bool:
	for goal: Vector2 in targets:
		var here := Vector2(actor.position.x,actor.position.z)
		var budget := ceili(here.distance_to(goal)*32)+155
		var reached := false
		for tick in budget:
			here = Vector2(actor.position.x,actor.position.z)
			var delta := goal-here
			if delta.length()<.39:
				reached = true
				break
			var local := Vector3(delta.x,0,delta.y).rotated(Vector3.UP,-town.camera.yaw)
			town.control.stick = -Vector2(local.x,local.z).normalized()*minf(1,delta.length()+.46)
			if video:
				var desired := atan2(delta.x,delta.y)
				if not heading_initialized:
					place_camera(here,desired)
					heading_initialized = true
				var yaw := camera.rotation.y-PI
				place_camera(here,rotate_toward(yaw,desired,.024))
				if ticks%24==0:
					draw_frame(output.path_join("frame-%05d.jpg"%saved_frames),true)
					saved_frames += 1
			await physics_frame
			ticks += 1
			travelled += here.distance_to(Vector2(actor.position.x,actor.position.z))
			if actor.position.y<-.35:
				break
		if not reached:
			check(false,"%s stopped at %s before %s"%[label,actor.position,goal])
			for index in actor.get_slide_collision_count():
				var hit := actor.get_slide_collision(index)
				print(hit.get_collider().get_path()," ",hit.get_position())
			return false
	check(true,label)
	return true

func comparison() -> void:
	town.hud.hide()
	var angles := [
		["01-distributore",Vector2(7.05,-26.45),.70,.015],
		["02-cabine",Vector2(-19.40,-11.98),2.42,-.01],
		["03-raccordo",Vector2(-21,-69.85),-1.58,-.025],
		["04-via-commerciale",district(-.3,7.7),-1.66,-.006],
		["05-campetto",district(-11,20),-.70,-.015],
	]
	if not baseline:
		angles += [["06-laghetto",Vector2(72.5,16.4),-2.04,-.025],
			["07-giardino",district(-4.3,78),-.69,-.03],
			["08-cortile",district(22.7,91.3),.62,-.015]]
	for angle in angles:
		place_camera(angle[1],angle[2],angle[3])
		await frames(4)
		draw_frame(output.path_join(angle[0]+".png"),false)

func phone_check() -> void:
	town.control.desktop = false
	town.hud.desktop = false
	town.hud.layout()
	var mini: Control = town.hud.get_node("MinimapFrame")
	var map_surface: Control = mini.get_child(0)
	var header: Rect2 = town.hud.at[&"pause"]
	# Model a landscape notch and the opposite safe inset in logical pixels.
	for key in [&"admin",&"pause"]:
		var control_header: Rect2 = town.hud.at[key]
		control_header.position += Vector2(-62,18)
		town.hud.at[key] = control_header
	header = town.hud.at[&"pause"]
	town.hud.queue_redraw()
	map_surface.layout_map()
	check(mini.size.x == mini.size.y and mini.position.y>header.end.y
		and is_equal_approx(mini.position.x+mini.size.x,header.end.x),"square minimap below safe-area header")
	var stick_area := Rect2(town.hud.joy_home-Vector2.ONE*72,Vector2.ONE*144)
	check(not mini.get_rect().intersects(stick_area),"minimap does not overlap joystick")
	for key in town.hud.buttons:
		var button: Array = town.hud.buttons[key]
		check(not mini.get_rect().intersects(Rect2(button[0]-Vector2.ONE*button[1],Vector2.ONE*2.0*button[1])),"minimap clear of "+str(key))
	var north: Vector2 = map_surface.to_map(Vector2(0,10))-map_surface.to_map(Vector2.ZERO)
	check(north.y<0 and is_zero_approx(north.x),"map is north-up")
	var old_origin: Vector2 = map_surface.to_map(Vector2.ZERO)
	map_surface.last_position += Vector2(10,0)
	check(map_surface.to_map(Vector2.ZERO).x<old_origin.x,"map moves left when player moves east")
	map_surface.last_position -= Vector2(10,0)
	actor.rotation.y = PI*.5
	check(map_surface.heading_vector().x>.99,"white arrow follows east-facing character")
	actor.rotation.y = 0
	check(map_surface.heading_vector().y<-.99,"white arrow indicates north without rotating the map")
	var world: Node3D = town.town_map.district
	check(map_surface.district_point(world,Vector2.ZERO).distance_to(LINK.back())<.05,"road and Hood entrance meet on minimap")
	check(map_surface.district_point(world,Vector2(-15.45,22.58)).distance_to(district(-15.45,22.58))<.05,"court marker uses instantiated district transform")
	var touch := InputEventScreenTouch.new()
	touch.index = 4
	touch.position = town.hud.joy_home
	touch.pressed = true
	root.push_input(touch,true)
	var drag := InputEventScreenDrag.new()
	drag.index = 4
	drag.position = town.hud.joy_home+Vector2.UP*58
	root.push_input(drag,true)
	var was := actor.position
	await frames(28)
	check(actor.position.distance_to(was)>.45,"landscape touch joystick remains usable (%.2f m)"%actor.position.distance_to(was))
	touch.pressed = false
	root.push_input(touch,true)
	if DisplayServer.get_name()!="headless":
		place_camera(HOME,-.12)
		await frames(18)
		draw_frame(output.path_join("09-iphone-layout.png"),false)

func benchmark_scene() -> void:
	var frame_us := PackedFloat32Array()
	var draws := PackedInt32Array()
	for anchor in [[Vector2(7.05,-26.45),.70],[Vector2(-21,-69.85),-1.58],[district(-.3,7.7),-1.66],
		[district(-11.0,20.0),-.70]]:
		place_camera(anchor[0],anchor[1])
		for sample in 10:
			var start := Time.get_ticks_usec()
			RenderingServer.force_draw(false)
			root.get_texture().get_image()
			var elapsed := (Time.get_ticks_usec()-start)*.001
			if sample>=3:
				frame_us.append(elapsed)
				draws.append(int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)))
			await process_frame
	frame_us.sort()
	draws.sort()
	print("LOW_POWER_RENDER_MS P50 %.2f P95 %.2f, DRAW_CALLS MEDIAN %d, SAMPLES %d"%[
		frame_us[frame_us.size()/2],frame_us[int(frame_us.size()*.95)],draws[draws.size()/2],frame_us.size()])

func finish() -> void:
	if is_instance_valid(camera):
		camera.queue_free()
	unload_current_scene()
	await frames(3)
	quit(failures)

func run() -> void:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--output="):
			output = argument.trim_prefix("--output=")
		match argument:
			"--baseline": baseline = true
			"--video": video = true
			"--stills": stills = true
			"--phone": phone = true
			"--benchmark": benchmark = true
			"--reduced": reduced = true
	DirAccess.make_dir_recursive_absolute(output)
	change_scene_to_file("res://scenes/hood/pine_creek_hood.tscn")
	await scene_changed
	town = current_scene
	town.settings.sound = false
	actor = town.hero
	actor.reset_at(Vector3(HOME.x,.035,HOME.y))
	actor.rotation.y = 0
	if video or stills or phone or benchmark:
		town.camera.set_physics_process(false)
		actor.visual.hide()
		camera = Camera3D.new()
		camera.fov = 58.0
		camera.far = 105.0
		root.add_child(camera)
		camera.current = true
	if reduced:
		town.settings.low_power = true
		town.apply_power_mode()
		town.apply_town_render_profile()
	await frames(12)
	if stills:
		await comparison()
		await finish()
		return
	if benchmark:
		await benchmark_scene()
		await finish()
		return
	if phone:
		await phone_check()
		await finish()
		return
	if not await walkthrough("distributore, cabine, anello del bosco",PINE):
		await finish()
		return
	if not baseline and not await walkthrough("sentiero del laghetto e belvedere",LAKE):
		await finish()
		return
	if not await walkthrough("strada di contea verso Hood",LINK):
		await finish()
		return
	var entry := [district(0,7.2),district(-1.55,10.6),district(-2.6,17.1),district(-5.93,17.1),
		district(-8.8,17.1),district(-11,20)]
	if not await walkthrough("negozi, cordolo e ingresso al campetto",entry):
		await finish()
		return
	if baseline:
		var old_return := [district(-8.8,17.1),district(-5.95,17.1),district(-2.6,17.1),district(-1.3,36.7),
			district(18.5,36.7),district(18.5,7.0),district(1.1,7.0),district(0,.35)]
		if not await walkthrough("ritorno dal vicolo originale",old_return):
			await finish()
			return
	else:
		var new_return := [district(-19.15,27),district(-19.15,34.8),district(-19.1,57.5),district(-19.1,70.85),
			district(-19.1,81.95),district(-6.3,81.95),district(-1.1,82.6),district(-1.1,91.2),
			district(-1.1,104.9),district(3.2,105.9),district(18.35,105.9),district(18.35,89.0),
			district(18.35,64),district(18.35,36.7),district(18.35,7.0),district(1.1,7.0),district(0,.35)]
		if not await walkthrough("varco nord, giardino, isolati e cortile di ritorno",new_return):
			await finish()
			return
	var back := LINK.duplicate()
	back.reverse()
	back.append(HOME)
	await walkthrough("rientro a Pine Creek",back)
	town.control.stick = Vector2.ZERO
	check(actor.is_on_floor(),"personaggio a terra al ritorno")
	print("METRES %.2f  WALK_SECONDS %.2f  VIDEO_FRAMES %d"%[travelled,ticks/60.0,saved_frames])
	if not frame_times.is_empty():
		frame_times.sort()
		print("CAPTURE_MS P50 %.2f P95 %.2f"%[frame_times[frame_times.size()/2],frame_times[int(frame_times.size()*.95)]])
	await finish()
