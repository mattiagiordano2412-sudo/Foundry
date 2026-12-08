extends SceneTree
# Run with isolated XDG_DATA_HOME: this exercises the real boot/save flow.
const Progress := preload("res://scripts/story/prologue_progress.gd")
const State := Progress.Chapter
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func expect(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	failures += int(not ok)

func run() -> void:
	expect(not FileAccess.file_exists(Progress.SAVE_PATH), "isolated, clean campaign save")
	if failures > 0:
		quit(failures)
		return
	expect(Progress.unlock_island() == OK, "prologue unlock is writable")
	var world: Node = load(Progress.WORLD).instantiate()
	world.settings = world.settings.duplicate()
	world.settings.sound = false
	root.add_child(world)
	current_scene = world
	for k in 6:
		await physics_frame
	var chapter: Node3D = world.chapter
	if not is_instance_valid(chapter):
		expect(false, "normal island launch activates chapter")
		quit(failures)
		return
	expect(chapter.phase == State.TRAIN and chapter.arrival.global_position.is_finite(), "normal island launch starts at freight arrival")
	expect(chapter.motel.is_finite(), "Oasis Motel marker resolves on the live map")
	expect(is_instance_valid(chapter.stranger) and is_instance_valid(chapter.stranger.skeleton), "motel NPC has an initialized rig")
	var entry: Vector3 = chapter.arrival.global_position
	chapter.advance(.016, entry, false, false)
	expect(chapter.phase == State.TRAIN, "arrival cannot be marked while in a vehicle")
	chapter.advance(.016, entry, true, false)
	expect(chapter.phase == State.MOTEL and Progress.read_chapter().stage == State.MOTEL, "arrival advances and saves once on foot")
	var near: Vector3 = chapter.motel + Vector3(.35, 0, -.5)
	chapter.advance(.016, near, true, true)
	var readback := Progress.read_chapter()
	expect(readback.stage == State.VAN and readback.faction == &"" and readback.position == near, "photo interaction advances to the van and records position")
	expect(Progress.launch_scene() == Progress.WORLD, "saved chapter cannot repeat the prologue")
	chapter.advance(.016, near + Vector3(-90, 0, 0), true, false)
	var van: Node3D = chapter.task_van
	expect(is_instance_valid(van) and van.route.get_baked_length() >= 34.0, "van binds to a ground-supported route outside the motel")
	if is_instance_valid(van):
		var spawn := van.global_position
		chapter.advance(.016, spawn + Vector3(0, 0, 4), true, false)
		expect(not van.moving, "van holds until the motel exchange finishes")
		chapter.advance(4.0, spawn + Vector3(0, 0, 30), true, false)
		expect(not van.moving, "van waits until the player approaches")
		for _i in range(90):
			chapter.advance(1.0 / 60.0, spawn + Vector3(0, 0, 4), true, false)
		expect(van.moving and van.global_position.distance_to(spawn) >= 3.0, "approach starts the playable on-road pursuit")
		expect(is_instance_valid(van.roof) and chapter.pin.global_position.distance_to(van.global_position) < .02, "van has a boarding anchor and tracked mission pin")
		expect(Progress.read_chapter().stage == State.VAN, "pursuit stub does not auto-complete at the route end")
	world.queue_free()
	await process_frame
	print("CHAPTER_ONE_ARRIVAL_TEST failures=", failures)
	quit(failures)
