extends SceneTree
# Editor harness. Uses the overlay's exact prefabricated Oasis, real hero,
# camera and HUD skills. The surrounding floor is an isolated fixture.
const Oasis := preload("res://scripts/story/chapter_one_oasis.gd")
const Story := preload("res://scripts/story/chapter_one.gd")
const Progress := preload("res://scripts/story/prologue_progress.gd")
const State := Progress.Chapter

class PinBoard extends Node:
	var objective: Node3D
	var objective_label := ""

class Freight extends Node3D:
	func set_train_visible(_visible: bool) -> void: pass
	func boarding_position() -> Vector3: return Vector3(-6, 0, .45)

class Clock extends Node:
	var visual_hour := 12.0
	var light: DirectionalLight3D
	func set_hour(hour: float) -> void:
		visual_hour = fposmod(hour, 24.0)
		var gold := smoothstep(13.0, 18.0, visual_hour) * (1.0 - smoothstep(19.0, 20.0, visual_hour))
		var day := 1.0 if visual_hour >= 6.0 and visual_hour <= 19.5 else .14
		light.light_energy = lerpf(day, .84, gold)
		light.light_color = Color("#dce8f4").lerp(Color("#ffae77"), gold)

class World extends Node3D:
	var hero := SandboxHero.new()
	var control := SandboxInput.new()
	var camera := OrbitCamera.new()
	var hud := SandboxHUD.new()
	var minimap := PinBoard.new()
	var stage := Node3D.new()
	var island := Node3D.new()
	var day_night := Clock.new()
	var paused := false
	var admin := false
	var home := Vector3.ZERO
	var home_yaw := 0.0
	var shop_robbery: Node3D

var world := World.new()
var story := Story.new()
var site := Oasis.new()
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
	var point := world.hud.mission_button().get_center()
	touch(point, true, 6)
	await physics_frame
	touch(point, false, 6)
	await physics_frame

func aim(goal: Vector3) -> void:
	var delta := (goal - world.hero.global_position).slide(Vector3.UP)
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
	if FileAccess.file_exists(Progress.SAVE_PATH):
		expect(false, "use an empty isolated XDG_DATA_HOME")
		quit(1)
		return
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):
			output = arg.trim_prefix("--capture-dir=")
			RenderingServer.render_loop_enabled = false
	root.size = Vector2i(1280, 720)
	root.content_scale_size = root.size
	root.add_child(world)
	world.add_child(world.stage)
	world.stage.add_child(world.island)
	world.add_child(world.minimap)
	world.add_child(world.day_night)
	var env := WorldEnvironment.new()
	var backdrop := Environment.new()
	backdrop.background_mode = Environment.BG_COLOR
	backdrop.background_color = Color("#8c9da7")
	backdrop.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	backdrop.ambient_light_color = Color("#9b9ba8")
	backdrop.ambient_light_energy = .66
	env.environment = backdrop
	world.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-26, -32, 0)
	sun.shadow_enabled = true
	world.add_child(sun)
	world.day_night.light = sun
	world.stage.add_child(site)
	site.name = "OasisStoryMotel"
	site.dress(world.island, Vector3.ZERO, Vector3.BACK)
	site.part(Vector3(0, -.2, -1), Vector3(34, .4, 25), Color("#5d6468"), true)
	var freight := Freight.new()
	world.stage.add_child(freight)
	var tuning := SandboxTuning.new()
	world.add_child(world.control)
	world.control.desktop = false
	world.stage.add_child(world.hero)
	world.hero.setup(world.control, tuning)
	world.stage.add_child(world.camera)
	world.camera.setup(world.hero, world.control, tuning)
	world.add_child(world.hud)
	world.hud.setup(world.control, false, false, null, tuning.max_enemies)
	world.hud.command.connect(func(action: String):
		if action == "mission":
			world.control.push(&"mission"))
	world.stage.add_child(story)
	for i in 4:
		await physics_frame
	var seed := Vector3(-5.65, .04, .45)
	expect(Progress.save_chapter(State.MOTEL, seed, &"", Progress.SAVE_PATH, 0.0) == OK, "seed the saved station approach")
	story.install(world, freight, freight)
	physics_frame.connect(func():
		world.hero.camera_yaw = world.camera.yaw
		# Stop at VAN so this fixture never needs the full city or route system.
		if story.phase != State.VAN_CHASE:
			story.advance(1.0 / 60.0, world.hero.global_position, true, world.control.take(&"mission")))
	expect(await until(func(): return story.rest.kind == &"mistake", 50), "walking visitor starts the POV gag without a button")
	expect(world.minimap.objective == null, "exploration and passerby have no public pin")
	story.on_world_respawn()
	expect(story.phase == State.MOTEL and world.camera.camera.current and not world.control.blocked,
		"interruption restores camera and movement without skipping the gag")
	expect(await until(func(): return story.rest.kind == &"mistake" and story.rest.elapsed > .5, 120), "the original photo appears in the POV")
	await capture("01-foto")
	expect(await until(func(): return story.rest.kind == &"mistake" and story.rest.elapsed > 1.83, 120), "the hand reaches toward the shoulder")
	await capture("02-spalla")
	expect(await until(func(): return story.rest.kind == &"mistake" and story.rest.elapsed > 2.64, 100), "first-person close-up plays")
	await capture("03-equivoco")
	expect(await until(func(): return story.phase == State.MOTEL_ACCESS, 100), "gag checkpoints the access search")
	world.control.looking = Vector2(-PI / .0031, 0)
	await physics_frame
	expect(await walk(Vector3(-.95, 0, -.50)), "approach the motel frontage")
	aim(Vector3(-.95, .27, -1.90))
	await jump()
	expect(await walk(Vector3(-.95, .27, -1.90)), "jump onto the existing porch")
	await mission()
	expect("bloccata" in world.hud.mission_brief[1] and story.phase == State.MOTEL_ACCESS, "locked door gives feedback")
	expect(await walk(Vector3(.65, .27, -2.04)), "reach the alternate window")
	aim(Vector3(.65, .27, -3.72))
	await jump()
	await walk(Vector3(.65, .27, -3.74))
	expect(await until(func(): return story.phase == State.MOTEL_REST, 40), "normal jump enters through the window")
	if story.phase != State.MOTEL_REST:
		quit(1)
		return
	expect(await walk(Vector3(-.21, .27, -4.47)), "walk to the bed inside")
	await capture("04-letto")
	await mission()
	expect(await until(func(): return story.rest.kind == &"sleep" and story.rest.elapsed > 3.8, 270), "rest uses the exterior pullback and timelapse")
	await capture("05-riposo")
	expect(await until(func(): return story.phase == State.MOTEL_EXIT, 100), "rest saves morning while still inside")
	expect(world.camera.camera.current and not world.control.blocked and world.day_night.visual_hour > 7.0,
		"morning restores standard camera and movement")
	expect(await walk(Vector3(.65, .27, -3.43)), "return to the window from inside")
	aim(Vector3(.65, .27, -1.96))
	await jump()
	await walk(Vector3(.65, .27, -1.97))
	expect(story.phase == State.VAN_CHASE and Progress.read_chapter().stage == State.VAN_CHASE, "the van is unlocked only after climbing back outside")
	for stage in [State.ROBBERY, State.RETURN, State.BASE, State.COMPLETE, State.MOTEL_ACCESS, State.MOTEL_REST, State.MOTEL_EXIT]:
		var path := "user://compatibility.cfg"
		var faction := &"duke" if stage in [State.BASE, State.COMPLETE] else &""
		expect(Progress.save_chapter(stage, seed, faction, path, 0.0) == OK
			and Progress.read_chapter(path).stage == stage and Progress.read_chapter(path).faction == faction,
			"phase and faction round trip: " + str(stage))
	quit(failures)
