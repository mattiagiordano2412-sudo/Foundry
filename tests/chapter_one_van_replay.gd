extends SceneTree
# Start from a saved arrival at the motel. Every transition after loading
# uses normal movement, Jump, combat and the campaign's mission input.
const Progress := preload("res://scripts/story/prologue_progress.gd")
const State := Progress.Chapter
var world: Node
var chapter: Node
var touch := false

func _initialize() -> void: run.call_deferred()

func ticks(count: int) -> void:
	for i in count:
		await physics_frame

func press(action: StringName) -> void:
	if not touch:
		world.control.push(action)
		return
	var point: Vector2 = world.hud.mission_button().get_center() if action == &"mission" else world.hud.buttons[action][0]
	for down: bool in [true, false]:
		var event := InputEventScreenTouch.new()
		event.index = 4
		event.position = point
		event.pressed = down
		root.push_input(event, true)

func drive(target: Vector3, tolerance: float, ease := 1.4) -> void:
	var direction: Vector3 = (target - world.hero.global_position).slide(Vector3.UP)
	var local := direction.rotated(Vector3.UP, -world.hero.camera_yaw)
	world.control.stick = -Vector2(local.x, local.z).normalized() * clampf(direction.length() / ease, .44, 1.0) if direction.length() > tolerance else Vector2.ZERO

func fail(message: String) -> void:
	push_error(message)
	quit(1)

func run() -> void:
	if FileAccess.file_exists(Progress.SAVE_PATH):
		fail("Use an isolated XDG_DATA_HOME")
		return
	touch = "--touch" in OS.get_cmdline_user_args()
	# This is a load fixture, not a phase transition in the replay.
	# Supply the shipped Oasis coordinates when running on Dex's pack.
	var motel := Vector3(1094.216, 1.44, 389.8425)
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--motel="):
			var parts := arg.trim_prefix("--motel=").split_floats(",")
			motel = Vector3(parts[0], parts[1], parts[2])
	if Progress.save_chapter(State.MOTEL, motel, &"", Progress.SAVE_PATH, 0.0) != OK:
		fail("Could not save start")
		return
	change_scene_to_file(Progress.WORLD)
	await scene_changed
	world = current_scene
	for i in 2400:
		if is_instance_valid(world.chapter):
			break
		await process_frame
	chapter = world.chapter
	if not is_instance_valid(chapter):
		fail("Campaign scene did not load")
		return
	await ticks(6)
	world.hud.desktop = not touch
	world.control.desktop = not touch
	press(&"mission")
	await ticks(4)
	var van: Node3D = chapter.task_van
	if not is_instance_valid(van):
		fail("No van after motel interaction")
		return
	if not await board(van):
		fail("Could not reach roof with normal control")
		return
	if "--retry" in OS.get_cmdline_user_args():
		for i in 540:
			await physics_frame
			drive(van.to_global(Vector3(0, 0, -6.04)), .14)
			if van.missed:
				break
		if not van.missed or is_instance_valid(van.agent) or world.control.blocked or chapter.phase != State.VAN:
			fail("Failed attempt did not clean up and release input")
			return
		print("VAN RETRY: failed attempt cleaned up")
		if not await board(van):
			fail("Could not board on the second attempt")
			return
	press(&"claws")
	for i in 2200:
		await physics_frame
		if chapter.phase == State.CRASH:
			break
		if van.missed:
			fail("Encounter lost roof support (%s) at %s, tick %d" % [van.miss_reason, van.to_local(world.hero.global_position), i])
			return
		var anchor := van.to_global(Vector3(0, 2.26, -.05))
		if van.cleared and not van.supported_on_roof(world.hero, true):
			anchor = van.to_global(Vector3(2.15, 0, -5.9))
		if is_instance_valid(van.agent) and not van.cleared:
			var target: Vector3 = van.agent.global_position
			var heading: Vector3 = (target-world.hero.global_position).slide(Vector3.UP).normalized()
			if world.hero.global_position.distance_to(target) > 1.25:
				anchor = target - heading * .98
			else:
				anchor = world.hero.global_position + heading * .10
				if i % 11 == 0:
					press(&"heavy")
		drive(anchor,.035)
	if chapter.phase != State.CRASH or not is_instance_valid(chapter.billboard):
		fail("No natural crash after the encounter")
		return
	for i in 360:
		await physics_frame
		var local: Vector3 = van.to_local(world.hero.global_position)
		var target := van.to_global(Vector3(0, .1, -5.45))
		if local.y < .55:
			break
		drive(target, .10)
	for i in 360:
		await physics_frame
		var target: Vector3 = chapter.saved_crash_mark
		drive(target, .7)
		if world.hero.global_position.distance_to(target) < 2.8:
			press(&"mission")
			await ticks(3)
			break
	print("VAN END ",chapter.phase," blocked ",world.control.blocked)
	if chapter.phase != State.ROBBERY or world.control.blocked:
		fail("Could not inspect the billboard with active input")
		return
	if "--reload" in OS.get_cmdline_user_args():
		change_scene_to_file(Progress.launch_scene())
		await scene_changed
		world = current_scene
		for i in 2400:
			if is_instance_valid(world.chapter): break
			await process_frame
		await ticks(3)
		if not is_instance_valid(world.chapter) or world.chapter.phase != State.ROBBERY or is_instance_valid(world.chapter.task_van) or world.control.blocked:
			fail("The crash or reveal was repeated after loading")
			return
		print("VAN RELOAD: robbery objective retained")
	quit(0)

func board(van: Node3D) -> bool:
	var next_jump := 0
	for i in 1350:
		await physics_frame
		var relative := van.to_local(world.hero.global_position)
		var aligned := absf(relative.x) < .35
		var behind := relative.z < -5.78
		if van.boarded:
			break
		if not van.boarding and van.near_rear(world.hero.global_position):
			press(&"mission")
		var point := Vector3(0, 0, -0.90 if van.boarding and aligned else -6.06)
		if not aligned and not behind:
			point.x = relative.x
		drive(van.to_global(point), .11, 1.4 if van.boarding else .36)
		if van.boarding and aligned and world.hero.is_on_floor() and i >= next_jump:
			if relative.z > -5.8 and relative.z < -4.6 and relative.y < .28:
				press(&"jump")
				next_jump = i + 25
		if i % 200 == 0:
			print("VAN APPROACH ", relative, " boarding=",van.boarding," floor=",world.hero.is_on_floor())
	print("VAN ROOF native support ",van.boarded and van.supported_on_roof(world.hero))
	return van.boarded
