extends SceneTree

const Progress = preload("res://scripts/story/prologue_progress.gd")
const Mission = preload("res://scripts/story/duke_first_job.gd")
const StreetPath = preload("street_path.gd")

var world: Node3D
var actor: CharacterBody3D
var mission: Node3D
var failures := 0
var maximum_height := 0.0
var ticks := 0
var recording := false

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var args := OS.get_cmdline_user_args()
	recording = "--record-scenes" in args
	root.size = Vector2i(854, 480) if recording else Vector2i(1280, 720)
	root.content_scale_size = root.size
	var resume_before := "--resume-before" in args
	var resume := "--resume" in args or resume_before
	if not resume and not "--complete" in args:
		check(not FileAccess.file_exists(Progress.SAVE_PATH), "isolated campaign profile")
		Progress.save_chapter(Progress.Chapter.BASE, Vector3(33, 3.184, 176), &"duke")
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	if not check(await wait_for(func(): return is_instance_valid(current_scene) and current_scene.scene_file_path == Progress.WORLD and is_instance_valid(current_scene.get_node_or_null("Incarico di Duke")), 1700), "real app boot creates the packed Duke module"):
		quit(1)
		return
	world = current_scene
	actor = world.hero
	mission = world.get_node("Incarico di Duke")
	for i in 145:
		await physics_frame
	world.hud.desktop = false
	world.control.desktop = false
	world.hud.layout()
	if recording:
		world.hud.can_admin = false
		world.camera.camera.far = 108.0
		world.main_light.directional_shadow_max_distance = 23.0
		world.main_light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
		root.msaa_3d = Viewport.MSAA_DISABLED
		root.scaling_3d_scale = 0.72
	if "--complete" in args:
		check(await wait_for(func(): return mission.active, 240), "completion reopens in the packed game")
		check(mission.step == Mission.Step.COMPLETE, "completed mission is saved")
		quit(failures)
		return
	if not resume:
		if not check(await walk(Vector2(33, 173), 140), "touch approaches the original Duke entrance"):
			quit(failures)
			return
		await interact()
		if not check(await wait_for(func(): return mission.active, 1600), "the real welcome hands off to the optional mission"):
			quit(failures)
			return
		check(mission.step == Mission.Step.OFFER, "proximity and welcome leave the offer optional")
		check(world.minimap.objective != mission.mission_pin or not is_instance_valid(world.minimap.objective), "optional offer never steals GPS")
		if mission.action_at_player().is_empty():
			await walk(Vector2(32.8, 172.7), 120)
		record_start("01-Il-registro")
		await interact()
		if not check(await wait_for(func(): return mission.step == Mission.Step.WORKSHOP, 120), "the existing touch action accepts the job"):
			quit(failures)
			return
		check(mission.scene_name == &"briefing" and world.control.blocked, "the fresh scene starts only after talking to Duke")
		check(mission.scene_camera.cull_mask == world.camera.camera.cull_mask, "scene camera keeps the normal visibility layers")
		check(await wait_for(func(): return not mission.delayed_objective, 2100), "the briefing finishes before the street objective")
		record_end("01-Il-registro")
		check(not world.control.blocked, "the original camera and input resume after the briefing")
		check(world.minimap.objective == mission.mission_pin, "the GPS to the workshop starts after the briefing")
	else:
		var expected := Mission.Step.JAMMED if resume_before else Mission.Step.RETURN
		if not check(await wait_for(func(): return mission.active and mission.step == expected, 300),
				"new Godot process resumes the exact workshop stage"):
			quit(failures)
			return
		var distance := 4.5 if resume_before else 2.0
		check(actor.global_position.distance_to(Mission.BAG_POSITION) < distance, "resumes at the physical workshop checkpoint")
	var duke: Node3D = world.chapter.base_actor
	if not check(is_instance_valid(duke) and duke.person.id == Mission.DUKE_ACTOR_ID, "uses the original Duke character"):
		quit(failures)
		return
	var duke_count := 0
	for child in duke.get_parent().get_children():
		if child.get_script() == duke.get_script() and child.person.id == Mission.DUKE_ACTOR_ID:
			duke_count += 1
	check(duke_count == 1, "Duke is present exactly once")
	var street := StreetPath.new()
	street.scan(actor)
	if not resume:
		var roof := "--roof" in args
		if not await route([Vector2(33, 176.7), Vector2(42.4, 176.7)]) or not await walk_street(street, Vector3(32, 1.60, 136)):
			quit(failures)
			return
		ticks = 0
		maximum_height = actor.global_position.y
		var reached := false
		if roof:
			reached = await route([Vector2(32, 135), Vector2(32, 126), Vector2(32, 121), Vector2(32, 116.8)])
			if reached:
				record_start("02-La-saracinesca")
				reached = await route([Vector2(34.5, 116.6), Vector2(35.0, 112.6)])
		else:
			if "--miss" in args and not await miss_roof_jump():
				quit(failures)
				return
			reached = await walk_street(street, Mission.BAG_POSITION)
		if not reached:
			quit(failures)
			return
		if roof:
			check(await wait_for(func(): return actor.is_on_floor() and actor.global_position.y < 3.0, 150), "drops safely from the roof into the original courtyard")
		print("ROUTE roof=", roof, " ticks=", ticks, " max_y=", maximum_height)
		if not "--miss" in args:
			check(maximum_height > 7.5 if roof else maximum_height < 5.0, "chosen path crosses actual roof or stays at street level")
	if not resume or resume_before:
		if not check(await wait_for(func(): return mission.step == Mission.Step.JAMMED and not mission.delayed_objective, 650),
				"the physical shutter changes the plan on approach"):
			quit(failures)
			return
		check(mission.shutter.position.y < 0.15 and mission.action_at_player() != "Prendi", "the closed shutter prevents pickup")
		check(world.minimap.objective == mission.mission_pin and mission.mission_pin.global_position.distance_to(Mission.RELEASE_POSITION) < .05,
			"the GPS sends the player to the manual release after the radio line")
		if "--save-before" in args:
			quit(failures)
			return
		if not await route([Vector2(Mission.RELEASE_POSITION.x, Mission.RELEASE_POSITION.z)]):
			quit(failures)
			return
		await interact()
		if not check(mission.step == Mission.Step.OPEN, "the same touch control works the release"):
			quit(failures)
			return
		check(await wait_for(func(): return mission.shutter.position.y > 1.0, 110), "the shutter physically rises")
		if not await route([Vector2(Mission.BAG_POSITION.x, Mission.BAG_POSITION.z)]):
			quit(failures)
			return
		check(world.minimap.objective == mission.mission_pin and mission.mission_pin.global_position.distance_to(Mission.BAG_POSITION) < .05,
			"GPS returns to the bag after restoring access")
		check(actor.global_position.distance_to(Mission.BAG_POSITION) < 2.45, "player is genuinely within bag reach")
		world.paused = true
		await process_frame
		await process_frame
		check(world.minimap.objective != mission.mission_pin, "paused mission does not overwrite native navigation")
		world.paused = false
		await physics_frame
		await process_frame
		check(world.minimap.objective == mission.mission_pin, "unpausing restores only the active mission target")
		await interact()
		if not check(mission.step == Mission.Step.RETURN, "recovers the workshop bag through the existing touch control"):
			quit(failures)
			return
		record_end("02-La-saracinesca")
		check(world.minimap.objective == mission.mission_pin and mission.mission_pin.global_position.distance_to(mission.contact()) < .05,
			"collecting the bag retargets GPS to Duke")
		if "--save" in args:
			world.remember_location()
			quit(failures)
			return
	if not await walk_street(street, Vector3(42.4, 2.45, 176.7)) or not await route([Vector2(33, 176.7), Vector2(32.8, 173)]):
		quit(failures)
		return
	record_start("03-Sotto-protezione")
	await interact()
	if not check(mission.step == Mission.Step.COVER and mission.scene_name == &"arrivo", "Duke takes the ledger and calls the player inside"):
		quit(failures)
		return
	check(not world.chapter.photo.visible, "Duke keeps the photo private while the patrol is approaching")
	check(await wait_for(func(): return not mission.delayed_objective, 800), "Duke hands controls back to reach real cover")
	if not await route([Vector2(Mission.COVER_POSITION.x, Mission.COVER_POSITION.z)]):
		quit(failures)
		return
	await interact()
	if not check(mission.step == Mission.Step.TRUST and mission.scene_name == &"copertura", "the shelter starts the Task Force encounter"):
		quit(failures)
		return
	check(is_instance_valid(mission.jeep) and is_instance_valid(mission.officer), "the scene stages the original Task Force Jeep and an officer")
	check(await wait_for(func(): return not mission.delayed_objective, 1650), "Duke turns the patrol away")
	check(not is_instance_valid(mission.jeep) and not world.control.blocked, "the patrol leaves and the player regains control")
	record_end("03-Sotto-protezione")
	record_start("04-La-foto")
	await interact()
	if not check(mission.step == Mission.Step.RESEARCH, "the photo is shown only by choice after trust"):
		quit(failures)
		return
	check(await wait_for(func(): return not mission.delayed_objective, 1100), "Eli asks for time to check")
	if not await route([Vector2(Mission.LOCKER_POSITION.x, Mission.LOCKER_POSITION.z)]):
		quit(failures)
		return
	await interact()
	if not check(mission.step == Mission.Step.REPORT, "the player secures the ledger while Eli follows up"):
		quit(failures)
		return
	check(await wait_for(func(): return not mission.delayed_objective, 570), "Eli finishes the call before delivering news")
	if not await route([Vector2(33.05, 170.4)]):
		quit(failures)
		return
	await interact()
	check(mission.step == Mission.Step.COMPLETE, "Duke closes the mission after the vacation news")
	check(await wait_for(func(): return not mission.delayed_objective, 1050), "the last scene returns to free play")
	record_end("04-La-foto")
	check(world.minimap.objective != mission.mission_pin and not world.control.blocked, "free play restores normal navigation and input")
	check(Progress.read_chapter().faction == &"duke", "the native faction choice survives")
	quit(failures)

func record_start(label: String) -> void:
	if recording:
		RenderingServer.render_loop_enabled = true
		print("RECORD START ", label, " ", Engine.get_process_frames())

func record_end(label: String) -> void:
	if recording:
		print("RECORD END ", label, " ", Engine.get_process_frames())
		RenderingServer.render_loop_enabled = false

func miss_roof_jump() -> bool:
	if not await route([Vector2(32, 132), Vector2(32, 129.5)]):
		return false
	var jump := Vector2.INF
	for y in range(430, 711, 10):
		for x in range(1000, 1271, 10):
			var point := Vector2(x, y)
			if world.hud.button_at(point) == &"jump":
				jump = point
				break
		if jump.is_finite():
			break
	if not check(jump.is_finite(), "finds the original touch jump button"):
		return false
	touch(jump, true, 8)
	var left_ramp := await walk(Vector2(35.0, 129.5), 185)
	touch(jump, false, 8)
	if not check(left_ramp and await wait_for(func(): return actor.is_on_floor() and actor.global_position.y < 3.0, 180),
			"missed jump lands on the original street"):
		return false
	return check(mission.step == Mission.Step.WORKSHOP, "a missed jump keeps the workshop objective active")

func walk_street(street: RefCounted, destination: Vector3) -> bool:
	for attempt in 3:
		if attempt > 0:
			street.scan(actor, true)
		var path: Array[Vector2] = street.find(actor.global_position, destination)
		if path.is_empty():
			continue
		path.append(Vector2(destination.x, destination.z))
		var clear := true
		for point: Vector2 in path:
			if not await walk(point, 360):
				clear = false
				for i in actor.get_slide_collision_count():
					var collider = actor.get_slide_collision(i).get_collider()
					print("REROUTE collision ",collider)
				print("REROUTE ",attempt," at ",actor.global_position," blocked toward ",point)
				break
		if clear:
			return check(true, "native touch walk reaches " + str(destination))
	return check(false, "all test routes blocked toward " + str(destination))

func route(waypoints: Array) -> bool:
	for waypoint: Vector2 in waypoints:
		if not check(await walk(waypoint, 360), "touch reaches %s from %s" % [waypoint, actor.global_position]):
			return false
	return true

func walk(destination: Vector2, budget: int) -> bool:
	var home: Vector2 = world.hud.joy_home
	touch(home, true, 3)
	var reached := false
	for i in budget:
		var offset := Vector3(destination.x - actor.global_position.x, 0,
			destination.y - actor.global_position.z)
		if offset.length() <= 0.42:
			reached = true
			break
		offset = offset.rotated(Vector3.UP, -float(world.camera.yaw))
		var drag := InputEventScreenDrag.new()
		drag.index = 3
		drag.position = home - Vector2(offset.x, offset.z).normalized() * 55.0
		root.push_input(drag, true)
		await physics_frame
		maximum_height = maxf(maximum_height, actor.global_position.y)
		ticks += 1
	touch(home, false, 3)
	return reached

func interact() -> void:
	var position: Vector2 = world.hud.mission_button().get_center()
	print("INTERACT ",world.hud.mission_brief," at ",actor.global_position," :: ",position)
	touch(position, true, 7)
	await physics_frame
	touch(position, false, 7)
	for i in 4:
		await physics_frame

func touch(position: Vector2, pressed: bool, pointer: int) -> void:
	var event := InputEventScreenTouch.new()
	event.position = position
	event.pressed = pressed
	event.index = pointer
	root.push_input(event, true)

func wait_for(predicate: Callable, frames: int) -> bool:
	for i in frames:
		if predicate.call():
			return true
		await physics_frame
	return predicate.call()

func check(ok: bool, detail: String) -> bool:
	print(("PASS " if ok else "FAIL ") + detail)
	failures += int(not ok)
	return ok
