extends SceneTree
# Start from a saved arrival at the motel. Interact through Godot keyboard/touch.
const Cast := preload("res://scripts/story/chapter_one_speaking_cast.gd")
const Progress := preload("res://scripts/story/prologue_progress.gd")
const State := Progress.Chapter
const Film := preload("res://scripts/story/chapter_one_witness_film.gd")
const Run := preload("res://scripts/missions/shop_robbery.gd")
var failures := 0

func _initialize() -> void: run.call_deferred()

func expect(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL "), label)
	failures += int(not ok)

func mount() -> Node:
	var world: Node = load(Progress.WORLD).instantiate()
	world.settings = world.settings.duplicate()
	world.settings.sound = false
	root.add_child(world)
	current_scene = world
	for k in 6:
		await physics_frame
	return world

func until(test: Callable, frames: int) -> bool:
	for k in frames:
		if test.call():
			return true
		await physics_frame
	return test.call()

func press_mission() -> void:
	for down: bool in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = KEY_G
		event.pressed = down
		root.push_input(event, true)
		await physics_frame

func tap(at: Vector2) -> void:
	for down: bool in [true, false]:
		var event := InputEventScreenTouch.new()
		event.position = at
		event.pressed = down
		root.push_input(event, true)
		await process_frame

func take_frames(film: Control, output: String) -> void:
	for target: float in [.42, 1.65, 3.25]:
		expect(await until(func(): return film.elapsed >= target, 240), "film reaches %.2f sec" % target)
		RenderingServer.render_loop_enabled = true
		# The SubViewport renders on the frame after its texture first gets drawn.
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var path := output.path_join("witness-%05.2f.png" % target)
		expect(root.get_texture().get_image().save_png(path) == OK, "Godot frame saved: " + path)
		RenderingServer.render_loop_enabled = false

func set_fixture(output: String) -> void:
	# Editor-only composition fixture. It does not replace the live story venue.
	var shop := Run.new()
	shop.name = "FuelShopRobbery"
	root.add_child(shop)
	shop.install(Transform3D.IDENTITY, false)
	var film := Film.new()
	root.add_child(film)
	film.play(shop)
	physics_frame.connect(func(): film.advance(1.0 / 60.0))
	await take_frames(film, output)
	quit(failures)

func run() -> void:
	ProjectSettings.set_setting("input_devices/pointing/emulate_mouse_from_touch", false)
	var args := OS.get_cmdline_user_args()
	root.size = Vector2i(640, 360) if "--phone" in args else Vector2i(1280, 720)
	root.content_scale_size = root.size
	var output := ""
	for arg in args:
		if arg.begins_with("--capture-dir="):
			output = arg.trim_prefix("--capture-dir=")
			RenderingServer.render_loop_enabled = false
	if "--pine-set" in args and output != "":
		await set_fixture(output)
		return
	var key: StringName = &"duke" if "--duke" in args else &"swan"
	if "--reload" in args:
		var reloaded: Node = await mount()
		expect(reloaded.chapter.phase == State.BASE and reloaded.chapter.faction == key, "new launch restores confirmed " + String(key))
		expect(not is_instance_valid(reloaded.chapter.witness_film) and not reloaded.control.blocked, "confirmed choice never reopens the film and controls return")
		quit(failures)
		return
	if FileAccess.file_exists(Progress.SAVE_PATH):
		expect(false, "isolated, clean campaign save")
		quit(failures)
		return
	expect(Progress.save_chapter(State.SWAN, Vector3(1094.216, 1.44, 389.8425), &"", Progress.SAVE_PATH, 0.0) == OK, "seed only the motel arrival")
	var world: Node = await mount()
	var chapter: Node3D = world.chapter
	if not is_instance_valid(chapter) or not chapter.motel.is_finite():
		expect(false, "motel and chapter installed")
		quit(failures)
		return
	world.hero.reset_at(chapter.motel)
	var shop: Node3D = world.shop_robbery
	if "--admin" in args:
		world.admin_enabled = true
		world.open_market_practice()
		expect(shop.preview and shop.phase == Run.Phase.WITNESS, "real admin entry launches shop practice")
		await physics_frame
		expect(Progress.read_chapter().stage == State.SWAN and not is_instance_valid(chapter.witness_film), "admin rehearsal neither starts the film nor advances the story")
		quit(failures)
		return
	world.hud.desktop = false
	await physics_frame
	await press_mission()
	expect(chapter.phase == State.SWAN and chapter.offer_step >= 0 and not is_instance_valid(chapter.witness_film), "Rod speaks first with no film")
	expect(is_instance_valid(chapter.offer_actor) and chapter.offer_actor.person == Cast.PROFILES[&"swan"],
		"motel uses the same Rod profile as the base")
	expect(await until(func(): return chapter.phase == State.DUKE and world.hud.mission_brief.size() == 3 and not world.hud.mission_brief[2].is_empty(), 660), "Rod's offer unlocks the Duke prompt")
	expect(is_instance_valid(chapter.offer_actor) and chapter.offer_actor.person == Cast.PROFILES[&"recruiter"],
		"the motel recruiter is separate from Duke")
	await tap(world.hud.mission_button().get_center())
	var viewing := await until(func(): return is_instance_valid(chapter.witness_film) and chapter.witness_film.active, 12)
	expect(viewing and not world.control.blocked, "Duke's film starts with touch and does not own movement")
	if not viewing:
		quit(failures)
		return
	var film: Control = chapter.witness_film
	expect(film.z_index > world.hud.z_index and film.display.mouse_filter == Control.MOUSE_FILTER_IGNORE, "film stays above touch HUD and passes input")
	var joystick := InputEventScreenTouch.new()
	joystick.index = 3
	joystick.position = world.hud.joy_home + Vector2(26, 0)
	joystick.pressed = true
	root.push_input(joystick, true)
	expect(world.control.stick.x > .2, "native touch movement reaches the HUD during playback")
	var release := joystick.duplicate() as InputEventScreenTouch
	release.pressed = false
	root.push_input(release, true)
	expect(world.control.stick.is_zero_approx(), "touch is released normally during playback")
	var normal_color: Color = world.hud.modulate
	var visible_hud: bool = world.hud.visible
	world.paused = true
	world.update_heist(.016)
	var paused_at: float = film.elapsed
	await physics_frame
	expect(not film.visible and film.elapsed == paused_at, "pause hides and freezes the active film")
	world.paused = false
	await physics_frame
	expect(await until(func(): return film.visible and film.elapsed > paused_at, 30), "resume continues the same film")
	if output != "":
		await take_frames(film, output)
	for arg in args:
		if arg.begins_with("--capture-path="):
			await RenderingServer.frame_post_draw
			expect(root.get_texture().get_image().save_png(arg.trim_prefix("--capture-path=")) == OK, "Godot frame captured")
	expect(await until(func(): return chapter.phase == State.CHOOSE, 660), "film and second offer open the persisted choice")
	expect(not film.visible and not world.control.blocked and Progress.read_chapter().stage == State.CHOOSE, "film closes and CHOOSE is resumable")
	expect(world.hud.visible == visible_hud and world.hud.modulate == normal_color, "touch HUD state survives the film")
	if output != "":
		RenderingServer.render_loop_enabled = true
	chapter.find_bases()
	if chapter.bases.size() != 2:
		# Editor stand-in for the actual Archipelago base rooms.
		chapter.bases = {&"swan": chapter.motel + Vector3(2, 0, 0), &"duke": chapter.motel + Vector3(-2, 0, 0)}
		print("FIXTURE editor base positions; real interiors were not verified")
	await until(func(): return chapter.caption_time <= 0.0, 300)
	await press_mission()
	if not await until(func(): return is_instance_valid(chapter.chooser) and chapter.chooser.visible, 12):
		expect(false, "choice opens with normal mission input")
		quit(failures)
		return
	await process_frame
	var button: Button = chapter.chooser.button_duke if key == &"duke" else chapter.chooser.button_swan
	await tap(button.get_global_transform_with_canvas() * (button.size * .5))
	expect(Progress.read_chapter().stage == State.BASE and Progress.read_chapter().faction == key, "native touch persists " + String(key))
	expect(not film.visible and not world.control.blocked and not chapter.chooser.visible, "selection closes both overlays and restores controls")
	quit(failures)
