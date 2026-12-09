extends SceneTree
# Blank isolated XDG_DATA_HOME recommended. Movement and interactions use the
# normal touch HUD and movement controller. No player transform overrides.
const Sandbox := preload("res://scenes/prototypes/chapter_two_sandbox.tscn")
const Arena := preload("res://scripts/prototypes/chapter_two_sandbox.gd")
const SAVE := "user://unhinged_story.cfg"
var box_scene: Node
var stick_down := false
var failures := 0

func _initialize() -> void: run.call_deferred()

func expect(ok: bool, label: String) -> bool:
	print(("PASS " if ok else "FAIL "), label)
	failures += int(not ok)
	return ok

func ticks(count: int) -> void:
	for i in count:
		await physics_frame

func touch(point: Vector2, down: bool, index: int) -> void:
	var event := InputEventScreenTouch.new()
	event.position = point
	event.index = index
	event.pressed = down
	root.push_input(event, true)

func tap(point: Vector2) -> void:
	touch(point, true, 5)
	await physics_frame
	touch(point, false, 5)
	await physics_frame

func mission() -> void:
	await tap(box_scene.hud.mission_button().get_center())

func aim(goal: Vector3) -> void:
	var delta: Vector3 = (goal - box_scene.hero.global_position).slide(Vector3.UP)
	var local := delta.rotated(Vector3.UP, -box_scene.camera.yaw)
	if not stick_down:
		touch(box_scene.hud.joy_home, true, 1)
		stick_down = true
	var event := InputEventScreenDrag.new()
	event.position = box_scene.hud.joy_home - Vector2(local.x, local.z).normalized() * 61.0 * clampf(delta.length() / 1.0, .45, 1.0)
	event.index = 1
	root.push_input(event, true)

func release_stick() -> void:
	if stick_down:
		touch(box_scene.hud.joy_home, false, 1)
		stick_down = false

func walk(goal: Vector3, tolerance := .29) -> bool:
	for i in 550:
		if (box_scene.hero.global_position - goal).slide(Vector3.UP).length() < tolerance:
			release_stick()
			await ticks(3)
			return true
		aim(goal)
		await physics_frame
	release_stick()
	return expect(false, "walk target %s from %s" % [goal, box_scene.hero.global_position])

func capture(output: String, shot: String) -> void:
	if output.is_empty():
		return
	RenderingServer.render_loop_enabled = true
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var path := output.path_join(shot + ".png")
	expect(root.get_texture().get_image().save_png(path) == OK, "saved " + path)
	RenderingServer.render_loop_enabled = false

func pause_and_resume() -> void:
	var pause_point: Vector2 = box_scene.hud.at[&"pause"].get_center()
	await tap(pause_point)
	var held_time: float = box_scene.remaining
	var held_position: Vector3 = box_scene.hero.global_position
	var held_shutter: float = box_scene.shutter.position.y
	await ticks(90)
	expect(box_scene.paused and box_scene.remaining == held_time and box_scene.hero.global_position == held_position,
		"native touch Pause freezes the timer and player")
	expect(box_scene.shutter.position.y == held_shutter, "native touch Pause freezes the moving shutter")
	await tap(pause_point)
	await ticks(12)
	expect(not box_scene.paused and not box_scene.control.blocked and box_scene.remaining < held_time,
		"native touch Pause resumes the timer and releases controls")

func run() -> void:
	root.size = Vector2i(1280, 720)
	root.content_scale_size = root.size
	var args := OS.get_cmdline_user_args()
	var upper := "--upper" in args
	var walking := "--walk-only" in args or "--use-shelf" in args
	var output := ""
	for arg in args:
		if arg.begins_with("--capture-dir="):
			output = arg.trim_prefix("--capture-dir=")
	if output != "":
		RenderingServer.render_loop_enabled = false
	var had_save := FileAccess.file_exists(SAVE)
	var before := FileAccess.get_file_as_bytes(SAVE) if had_save else PackedByteArray()
	box_scene = Sandbox.instantiate()
	root.add_child(box_scene)
	current_scene = box_scene
	box_scene.control.desktop = false
	box_scene.hud.desktop = false
	box_scene.hud.layout()
	await ticks(12)
	await mission()
	expect(box_scene.phase == Arena.Phase.ENTRY, "entry never triggers at the spawn")
	if box_scene.duke:
		if not await walk(Vector3(6.7, 1.15, -7.3)):
			quit(failures)
			return
		expect(box_scene.hero.global_position.y > 1.0, "Duke reaches the raised panel on the ramp")
		await capture(output, "duke-entry")
		await mission()
		expect(box_scene.phase == Arena.Phase.PICKUP and box_scene.entrance_gate.collision_layer == 1
			and box_scene.deck_gate.collision_layer == 0, "Duke opens the raised exit and leaves the front gate closed")
		await walk(Vector3(6.7, 0, -3.93))
		await walk(Vector3(3.9, 0, -3.9))
	else:
		await walk(Vector3(0, 0, -9.60))
		await capture(output, "swan-entry")
		await mission()
		expect(box_scene.phase == Arena.Phase.PICKUP and box_scene.entrance_gate.collision_layer == 0, "Swan releases the front gate")
		await walk(Vector3(1.0, 0, -9.5))
		await walk(Vector3(1.0, 0, -6.65))
	await walk(Arena.PICKUP)
	expect(box_scene.phase == Arena.Phase.PICKUP and box_scene.return_gate.collision_layer == 0,
		"reaching the common pickup alone leaves the direct passage open")
	await mission()
	expect(box_scene.phase == Arena.Phase.CARRY and box_scene.return_gate.collision_layer == 1, "pickup closes the direct passage")
	var pause_during_shutter := "--pause-during-shutter" in args
	if pause_during_shutter:
		expect(box_scene.shutter.position.y > 0.0, "pause is tested before the shutter finishes moving")
		await pause_and_resume()
	await ticks(18)
	expect(is_zero_approx(box_scene.shutter.position.y), "the shutter reaches its visibly closed pose")
	await capture(output, "closed-gate")

	if not pause_during_shutter:
		await pause_and_resume()
	# Make the same wrong turn on both routes before choosing a detour.
	for i in 150:
		aim(Vector3(0, 0, 3.9))
		await physics_frame
	release_stick()
	expect(box_scene.hero.global_position.z < 1.42, "the shutter physically stops the direct route")
	if "--timeout" in args:
		var countdown: float = box_scene.remaining
		await ticks(ceili((countdown + .25) * 60.0))
		expect(box_scene.phase == Arena.Phase.RETRY and not box_scene.control.blocked and box_scene.return_gate.collision_layer == 0,
			"expiry restores the pickup and reopens the gate without blocking controls")
		await walk(Arena.PICKUP)
		expect(box_scene.phase == Arena.Phase.RETRY, "coming back on foot does not retry by proximity")
		await mission()
		expect(box_scene.phase == Arena.Phase.CARRY and box_scene.return_gate.collision_layer == 1, "retry re-arms the route change")

	if upper:
		await walk(Vector3(0, 0, -3.50))
		await walk(Vector3(6.7, 0, -3.51))
		var launch_z := .65 if "--later-jump" in args else .22
		await walk(Vector3(6.7, 1.98, launch_z), .10)
		expect(box_scene.hero.global_position.y > 1.80, "native movement climbs the east ramp")
		if not walking:
			await tap(box_scene.hud.buttons[&"run"][0])
			aim(Vector3(6.7, 2.0, 4.0))
			await tap(box_scene.hud.buttons[&"jump"][0])
		var airborne := false
		for i in 132:
			aim(Vector3(6.7, 2.0, 3.40))
			await physics_frame
			airborne = airborne or box_scene.hero.global_position.y > 2.20
			if box_scene.hero.global_position.z >= 2.65 and box_scene.hero.is_on_floor():
				break
		release_stick()
		expect(airborne == not walking and box_scene.hero.global_position.z >= 2.65 and box_scene.hero.global_position.y > 1.67,
			"upper crossing via %s reaches the far deck: %s" % ["recovery shelf" if walking else "jump", box_scene.hero.global_position])
		if box_scene.control.touch_running:
			await tap(box_scene.hud.buttons[&"run"][0])
		await capture(output, "upper-crossing")
		await walk(Vector3(6.7, 0.0, 7.64))
	else:
		await walk(Vector3(0, 0, -1.65))
		await walk(Vector3(-7.02, 0, -1.65))
		await walk(Vector3(-7.02, 0, 5.3))
		expect(box_scene.hero.global_position.y < .20 and box_scene.hero.global_position.z > 4.9, "west crossing stays at ground level")
		await capture(output, "ground-crossing")

	await walk(Arena.GOAL)
	expect(box_scene.phase == Arena.Phase.CARRY and not box_scene.hud.mission_brief[2].is_empty(), "the common goal waits for a separate interaction")
	await mission()
	expect(box_scene.phase == Arena.Phase.COMPLETE and not box_scene.control.blocked, "delivery completes at the same goal with controls active")
	print("TIME entry=%s route=%s gait=%s active=%.2fs remaining=%.2fs retry=%s" % [
		"Duke" if box_scene.duke else "Swan", "upper" if upper else "ground",
		"walk" if walking or not upper else "run-jump only on upper deck",
		Arena.WINDOW - box_scene.remaining, box_scene.remaining, "--timeout" in args])
	await capture(output, "delivered")
	expect(FileAccess.file_exists(SAVE) == had_save and (not had_save or FileAccess.get_file_as_bytes(SAVE) == before),
		"the campaign profile is byte-identical")
	expect(ProjectSettings.get_setting("application/run/main_scene") == "res://scenes/story/story_boot.tscn", "main scene is still campaign boot")
	quit(failures)
