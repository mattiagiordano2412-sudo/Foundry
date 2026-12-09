extends SceneTree
# Diagnostic only. --cut-now SIGKILLs this test process on Linux after the
# successful QTE. Always use an empty, isolated XDG_DATA_HOME for a first run.
const Progress := preload("res://scripts/story/prologue_progress.gd")
const State := Progress.Chapter
const Shop := preload("res://scripts/missions/shop_robbery.gd")

func _initialize() -> void: run.call_deferred()

func fail(reason: String) -> void:
	push_error(reason)
	quit(1)

func until(test: Callable, frames: int) -> bool:
	for i in frames:
		if test.call():
			return true
		await physics_frame
	return test.call()

func mission() -> void:
	for down: bool in [true, false]:
		var input := InputEventKey.new()
		input.physical_keycode = KEY_G
		input.pressed = down
		root.push_input(input, true)
		await physics_frame

func run() -> void:
	var args := OS.get_cmdline_user_args()
	var reloading := "--readback" in args
	if not reloading:
		if FileAccess.file_exists(Progress.SAVE_PATH) or Progress.unlock_island() != OK:
			fail("Expected a writable and isolated empty profile")
			return
	var world: Node = load(Progress.launch_scene()).instantiate()
	world.settings = world.settings.duplicate()
	world.settings.sound = false
	root.add_child(world)
	current_scene = world
	for i in 6:
		await physics_frame
	var chapter: Node3D = world.chapter
	var shop: Node3D = world.shop_robbery
	if not is_instance_valid(chapter) or not is_instance_valid(shop):
		fail("Expected an installed chapter and story shop")
		return
	if reloading:
		var persisted := Progress.read_chapter()
		print("READBACK venue=%s disk=%s live=%s shop=%s controls_blocked=%s" % [shop.name,
			State.keys()[persisted.stage], State.keys()[chapter.phase], Shop.Phase.keys()[shop.phase], world.control.blocked])
		if chapter.phase != persisted.stage or shop.phase != Shop.Phase.DORMANT or world.control.blocked:
			fail("Boot did not load the saved chapter stage in free movement")
			return
		quit(0)
		return

	# Seed only the pre-encounter checkpoint and player position, as in the
	# existing shop/QTE test. The story start, grapple and completion use G.
	var entry: Vector3 = shop.world_point(&"entry")
	if not chapter.checkpoint(State.ROBBERY, entry):
		fail("Could not seed the checkpoint before the encounter")
		return
	world.hero.reset_at(entry + Vector3.UP * .12)
	await physics_frame
	await mission()
	if not await until(func(): return shop.phase == Shop.Phase.WITNESS, 20):
		fail("Normal mission input did not start the story encounter")
		return
	world.hero.reset_at(shop.world_point(&"counter") + Vector3(0, .12, 1.05))
	if not await until(func(): return shop.phase == Shop.Phase.INTERVENE, 130):
		fail("Intervention did not open")
		return
	await mission()
	if shop.phase != Shop.Phase.GRAPPLE:
		fail("Normal mission input did not start the grapple")
		return
	if "--abandon" in args:
		world.reset_player()
		var saved := Progress.read_chapter()
		print("ABANDON shop=%s disk=%s" % [Shop.Phase.keys()[shop.phase], State.keys()[saved.stage]])
		quit(int(saved.stage != State.ROBBERY or shop.is_engaged()))
		return

	var resolved := [false]
	shop.resolved.connect(func(lethal: bool):
		resolved[0] = true
		var stage: int = Progress.read_chapter().stage
		print("RESOLVED venue=%s lethal=%s shop=%s disk=%s" % [shop.name, lethal,
			Shop.Phase.keys()[shop.phase], State.keys()[stage]])
		if "--cut-now" in args:
			var result := OS.kill(OS.get_process_id())
			fail("Could not terminate the audit process: " + error_string(result))
	)
	for i in Shop.GRAPPLE_TAPS:
		for tick in 8:
			await physics_frame
		await mission()
	if not resolved[0]:
		fail("The goal was not resolved using normal mission input")
		return
	await physics_frame
	var stage: int = Progress.read_chapter().stage
	print("NEXT_TICK disk=", State.keys()[stage])
	quit(int(stage != State.RETURN))
