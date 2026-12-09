extends SceneTree
# Archipelago replay. Use the assembled candidate or mount a source PCK for QA.
var world: Node3D
var story: Node3D
var site: Node3D
var failures := 0
var stick_down := false
var output := ""

func _initialize() -> void: run.call_deferred()

func expect(ok: bool, message: String) -> void:
	print(("PASS " if ok else "FAIL "), message)
	failures += int(not ok)

func until(test: Callable, frames: int) -> bool:
	for i in frames:
		if test.call():
			return true
		await physics_frame
	return test.call()

func touch(point: Vector2, down: bool, id: int) -> void:
	var event := InputEventScreenTouch.new()
	event.index = id
	event.position = point
	event.pressed = down
	root.push_input(event, true)

func mission() -> void:
	var point: Vector2 = world.hud.mission_button().get_center()
	touch(point, true, 6)
	await physics_frame
	touch(point, false, 6)
	await physics_frame

func aim(goal: Vector3) -> void:
	var delta: Vector3 = (goal - world.hero.global_position).slide(Vector3.UP)
	if not stick_down:
		touch(world.hud.joy_home, true, 1)
		stick_down = true
	var local := delta.rotated(Vector3.UP, -world.camera.yaw)
	var drag := InputEventScreenDrag.new()
	drag.index = 1
	drag.position = world.hud.joy_home - Vector2(local.x, local.z).normalized() * 61.0 * clampf(delta.length(), .45, 1.0)
	root.push_input(drag, true)

func jump() -> void:
	var point: Vector2 = world.hud.buttons[&"jump"][0]
	touch(point, true, 7)
	await physics_frame
	touch(point, false, 7)

func walk(goal: Vector3, tolerance := .27) -> bool:
	var found := await until(func():
		if (world.hero.global_position - goal).slide(Vector3.UP).length() < tolerance:
			return true
		aim(goal)
		return false, 260)
	if stick_down:
		touch(world.hud.joy_home, false, 1)
		stick_down = false
	for i in 4:
		await physics_frame
	if not found:
		print("WALK target=", goal, " at=", world.hero.global_position, " floor=", world.hero.is_on_floor())
	return found

func capture(name: String) -> void:
	if output.is_empty():
		return
	RenderingServer.render_loop_enabled = true
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	expect(root.get_texture().get_image().save_png(output.path_join(name + ".png")) == OK, "saved " + name)
	RenderingServer.render_loop_enabled = false

func run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--overlay=") and not ProjectSettings.load_resource_pack(arg.trim_prefix("--overlay=")):
			push_error("Cannot mount source patch")
			quit(1)
			return
		if arg.begins_with("--capture-dir="):
			output = arg.trim_prefix("--capture-dir=")
			RenderingServer.render_loop_enabled = false
	var progress = load("res://scripts/story/prologue_progress.gd")
	if FileAccess.file_exists(progress.SAVE_PATH):
		push_error("Use an isolated blank profile")
		quit(1)
		return
	# Fixture at the real frontage. All subsequent motion uses the HUD.
	root.size = Vector2i(1280,720)
	root.content_scale_size = root.size
	if progress.save_chapter(14, Vector3(-1922.0, 1.49, -810.50), &"", progress.SAVE_PATH, 0.0) != OK:
		quit(1)
		return
	var world_scene := load(progress.WORLD) as PackedScene
	world = world_scene.instantiate() as Node3D
	root.add_child(world)
	current_scene = world
	for i in 2000:
		if is_instance_valid(world.get("chapter")):
			break
		await process_frame
	story = world.get("chapter")
	if not is_instance_valid(story) or not is_instance_valid(story.rest.site):
		push_error("Expected mounted Archipelago")
		quit(1)
		return
	site = story.rest.site
	world.control.desktop = false
	world.hud.desktop = false
	world.hud.layout()

	expect(await until(func(): return is_instance_valid(story.task_van) and story.van_spotted and story.rest.kind == &"", 200), "driveway leads to the Task Force introduction")
	var van: Node3D = story.task_van
	if not is_instance_valid(van):
		quit(1)
		return
	print("LANE ", van.global_position, " direction=", van.global_basis.z, " end=", van.route.sample_baked(van.route.get_baked_length()), " shoulder=", van.billboard_ground, " hero=", world.hero.global_position)
	var good := await until(func(): return is_instance_valid(world.hero.parkour), 20)
	expect(good and van.chase_mode, "the native supersprint and moving platform are active")

	if not good:
		quit(1)
		return
	await capture("01-logo")
	# Enter the lower lane from the driveway, then chase along the pavement.
	var intercept: Vector3 = van.route.sample_baked(7.5)
	expect(await walk(intercept, .48), "touch reaches the initial chase lane")
	# The stock long jump requires extended claws as well as sprint.
	var claws: Vector2 = world.hud.buttons[&"claws"][0]
	touch(claws, true, 10)
	await physics_frame
	touch(claws, false, 10)
	expect(await until(func(): return world.hero.claws.state == 2, 95), "extend claws with the native HUD")
	# Double-press the stock Run control to arm the four-contact sprint.
	await until(func(): return van.distance >= van.shoulder_start - 7.55, 775)
	var runup: Vector3 = van.to_global(Vector3(0, 0, -35.0))
	expect(await walk(runup, .47), "walk to an unobstructed native run-up")
	var run_button: Vector2 = world.hud.buttons[&"run"][0]
	var jump_button: Vector2 = world.hud.buttons[&"jump"][0]
	touch(run_button, true, 8)
	touch(run_button, false, 8)
	await physics_frame
	touch(run_button, true, 8)
	touch(run_button, false, 8)
	var jump_at := -100
	for i in 560:
		var rel: Vector3 = van.to_local(world.hero.global_position)
		var behind: float = 21.3 - maxf(0.0, van.speed * 1.15)
		if van.distance >= van.shoulder_start - 7.7:
			behind = 21.3
		var goal: Vector3 = van.to_global(Vector3(0, 0, behind * 2.0))
		aim(goal)
		if i % 20 == 0:
			print("CHASE ", i, " local=", rel, " quad=", world.hero.graph.quad_mix, " van=", van.distance, " vel=", world.hero.velocity, " claws=", world.hero.claws.state, " charge=", world.hero.sprint_charge, " input=", world.control.stick, " running=", world.control.touch_running, " yaw=", world.hero.global_basis.z, " clip=", world.hero.graph.current)
		if jump_at < 0 and rel.z > -behind - .65 and rel.z < -behind + .65 and absf(rel.x) < 1.05 and world.hero.graph.quad_mix > .78:
			touch(jump_button, true, 9)
			jump_at = i
			print("JUMP at ", i, " local=", rel)
		if i == jump_at + 26:
			touch(jump_button, false, 9)
		if story.qte_active:
			break
		await physics_frame
	touch(run_button, false, 8)
	touch(world.hud.joy_home, false, 1)
	stick_down = false
	expect(world.hero.parkour.launches > 0, "real touch sprint uses the native super jump")
	expect(story.qte_active, "native roof contact arms Ribalta")
	if not story.qte_active:
		quit(1)
		return
	await capture("02-ribalta")
	for i in 4:
		var start := Vector2(525, 305)
		touch(start, true, 6)
		var drag := InputEventScreenDrag.new()
		drag.index = 6
		drag.position = start + Vector2(180, 0)
		drag.relative = Vector2(180, 0)
		root.push_input(drag, true)
		touch(drag.position, false, 6)
		await physics_frame
	expect(await until(func(): return story.phase == 15 and story.rest.kind == &"", 420), "swipes cause the real crash and return control")
	await capture("03-schianto")
	expect(await walk(story.saved_crash_mark, .95), "reach the roadside shelter from the wreck")
	expect(await until(func(): return story.rest.kind == &"reveal" and story.rest.elapsed > 1.6, 125), "walking away plays the reveal")
	await capture("04-maxicorp")
	expect(await until(func(): return progress.read_chapter().stage == 4 and not world.control.blocked, 175), "the reveal saves Pine Fuel and restores movement")
	quit(int(failures > 0))
