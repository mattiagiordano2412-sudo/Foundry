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
	if progress.save_chapter(1, Vector3(-1912.15, 1.44, -782.45), &"", progress.SAVE_PATH, 0.0) != OK:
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
		push_error("Expected the mounted Archipelago Oasis")
		quit(1)
		return
	site = story.rest.site
	world.control.desktop = false
	world.hud.desktop = false
	world.hud.layout()
	expect(await until(func(): return story.rest.kind == &"mistake" and story.rest.elapsed > .5, 135), "the authored frontage plays the photo beat")
	await capture("01-foto")
	expect(await until(func(): return story.rest.kind == &"mistake" and story.rest.elapsed > 1.83, 125), "handoff reaches the shoulder beat")
	await capture("02-spalla")
	await until(func(): return story.rest.kind == &"mistake" and story.rest.elapsed > 2.64, 105)
	await capture("03-equivoco")
	expect(await until(func(): return story.phase == 11, 140), "authored Oasis enters access search")
	if story.phase != 11:
		quit(1)
		return
	var forward := -site.global_basis.z
	var target_yaw := atan2(forward.x, forward.z)
	world.control.looking = Vector2(wrapf(world.camera.yaw - target_yaw, -PI, PI) / .0031, 0)
	await physics_frame
	expect(await walk(site.to_global(Vector3(-.95, 0, -.50))), "approach the real exterior")
	aim(site.to_global(Vector3(-.95, .27, -1.90)))
	await jump()
	expect(await walk(site.to_global(Vector3(-.95, .27, -1.90))), "step onto the real porch")
	await mission()
	expect("bloccata" in world.hud.mission_brief[1] and story.phase == 11, "door feedback leaves the access task active")
	await capture("04-finestra")
	expect(await walk(site.to_global(Vector3(.65, .27, -2.04))), "reach the open window")
	aim(site.to_global(Vector3(.65, .27, -3.72)))
	await jump()
	await walk(site.to_global(Vector3(.65, .27, -3.74)))
	expect(await until(func(): return story.phase == 12, 45), "ordinary jump enters the real room")
	if story.phase != 12:
		quit(1)
		return
	expect(await walk(site.to_global(Vector3(-.21, .27, -4.47))), "reach the real bed")
	await capture("05-letto")
	await mission()
	expect(await until(func(): return story.rest.kind == &"sleep" and story.rest.elapsed > 3.80, 310), "actual day-night system during rest")
	await capture("06-riposo")
	expect(await until(func(): return story.phase == 13, 105), "morning saves after the exterior view")
	expect(not world.control.blocked and world.camera.camera.current, "true world restores movement and camera")
	expect(await walk(site.to_global(Vector3(.65, .27, -3.43))), "return to inside edge of the window")
	aim(site.to_global(Vector3(.65, .27, -1.96)))
	await jump()
	await walk(site.to_global(Vector3(.65, .27, -1.97)))
	expect(progress.read_chapter().stage == 14, "leaving the real room is the only van unlock")
	var moved: Node3D
	for car in world.fleet.parking_cars:
		if car.has_meta(&"story_relocated_freight_slot"):
			moved = car
			break
	expect(is_instance_valid(moved) and moved.global_position.distance_to(Vector3(-1926.689, 1.515, -814.9855)) < .20,
		"only the identified freight short_4x4 is relocated")
	quit(failures)
