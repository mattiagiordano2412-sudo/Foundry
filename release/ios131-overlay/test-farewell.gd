extends SceneTree
# Start after the faction choice. Use real HUD touch and campaign save paths.
const Progress := preload("res://scripts/story/prologue_progress.gd")
const State := Progress.Chapter
var failures := 0

func _initialize() -> void: run.call_deferred()

func expect(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL "), label)
	failures += int(not ok)

func until(test: Callable, frames: int) -> bool:
	for i in frames:
		if test.call():
			return true
		await physics_frame
	return test.call()

func touch(point: Vector2, down: bool, pointer: int) -> void:
	var event := InputEventScreenTouch.new()
	event.position = point
	event.index = pointer
	event.pressed = down
	root.push_input(event, true)

func tap(point: Vector2, pointer: int) -> void:
	touch(point, true, pointer)
	await physics_frame
	touch(point, false, pointer)
	await physics_frame

func local_grade(world: Node3D, at: Vector3, entry: Vector3) -> Vector3:
	var phys := world.get_world_3d().direct_space_state
	var floor := phys.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP*.43,at - Vector3.UP*.65,1))
	if floor.is_empty():
		return entry + Vector3.UP*.05 if at.distance_to(entry)<3 else at
	return Vector3(floor.position) + Vector3.UP*.04

func run() -> void:
	var args := OS.get_cmdline_user_args()
	var faction: StringName = &"duke" if "--duke" in args else &"swan"
	var is_swan := faction == &"swan"
	var reload := "--reload" in args
	root.size = Vector2i(1280,720)
	root.content_scale_size = root.size
	if not reload:
		if FileAccess.file_exists(Progress.SAVE_PATH):
			expect(false, "isolated, clean campaign save")
			quit(failures)
			return
		var motel := Vector3(-1921.143,1.395269,-783.0043)
		expect(Progress.save_chapter(State.BASE, motel, faction, Progress.SAVE_PATH, 0.0) == OK, "seed the saved faction choice")
	var world: Node = load(Progress.WORLD).instantiate()
	world.settings = world.settings.duplicate()
	world.settings.sound = false
	root.add_child(world)
	current_scene = world
	for k in 6:
		await physics_frame
	var chapter: Node3D = world.chapter
	if not is_instance_valid(chapter):
		expect(false, "campaign installed")
		quit(failures)
		return
	if reload:
		expect(chapter.phase == State.COMPLETE and chapter.faction == faction, "reload restores completed " + String(faction))
		expect(not is_instance_valid(chapter.base_arrival) and not is_instance_valid(chapter.base_actor), "reload leaves no door cue or contact")
		expect(not world.control.blocked and world.minimap.objective != chapter.pin, "reload resumes free movement and clears the chapter objective")
		quit(failures)
		return

	world.hud.desktop = false
	world.control.desktop = false
	chapter.find_bases()
	if not chapter.bases.has(faction):
		if "--authored-only" in args or not chapter.motel.is_finite():
			expect(false, "missing authored faction door")
			quit(failures)
			return
		var heading := Vector3.BACK if is_swan else Vector3.RIGHT
		chapter.bases[faction] = chapter.motel
		chapter.base_outward[faction] = heading
		print("FIXTURE uses the editor motel landing as a supplied doorway for ", faction)
	var entry: Vector3 = chapter.bases[faction]
	var facing: Vector3 = chapter.base_outward.get(faction, Vector3.BACK)
	var side := Vector3.UP.cross(facing.normalized())

	world.hero.reset_at(local_grade(world, entry + facing.normalized() * 5.5, entry))
	await until(func(): return is_instance_valid(chapter.base_arrival), 30)
	expect(chapter.phase == State.BASE and world.hud.mission_brief[2].is_empty(), "walking near the base from a distance cannot engage the arrival")
	var cue: Node3D = chapter.base_arrival
	if not is_instance_valid(cue):
		expect(false, "arrival cue near the supplied doorway")
		quit(failures)
		return
	expect(cue.swan == is_swan and is_instance_valid(cue.sign_pivot) == not is_swan, "chosen faction has its own style and response")
	expect(cue.find_children("*", "CollisionObject3D", true, false).is_empty(), "cue adds no body, wall or trigger")

	# Exercise the approach from each side. The floor and camera remain normal.
	for direction: float in [-1.0, 1.0]:
		world.hero.reset_at(local_grade(world, entry + side * direction * 2.0 + facing.normalized() * 1.10, entry))
		var has_prompt := await until(func(): return not world.hud.mission_brief[2].is_empty(), 25)
		print("BASE LATERAL ", direction," at=",world.hero.global_position," entry=",entry," outward=",facing," dist=",world.hero.global_position.distance_to(entry))
		expect(has_prompt and chapter.offer_step < 0 and not cue.engaged, "lateral approach exposes a prompt without triggering it")
		var stick_point: Vector2 = world.hud.joy_home + Vector2(28, 0)
		touch(stick_point, true, 5)
		expect(world.control.stick.x > .2 and not world.control.blocked, "normal touch movement is available beside the cue")
		await physics_frame
		touch(stick_point, false, 5)
		await physics_frame

	await tap(world.hud.mission_button().get_center(), 6)
	expect(chapter.offer_step >= 0 and cue.engaged and not world.control.blocked, "touch interaction starts the faction response with movement available")
	world.hero.reset_at(local_grade(world, entry + facing.normalized() * 5.5, entry))
	expect(await until(func(): return chapter.offer_step < 0, 25), "walking away cancels the invitation to show the photo")
	expect(Progress.read_chapter().stage == State.BASE and not cue.engaged, "cancel restores the cue and does not save completion")
	world.hero.reset_at(local_grade(world, entry + facing.normalized() * .42, entry))
	await until(func(): return not world.hud.mission_brief[2].is_empty(), 25)
	await tap(world.hud.mission_button().get_center(), 7)
	expect(await until(func(): return chapter.phase == State.COMPLETE, 260), "arrival reaches COMPLETE from the native touch prompt")
	var saved := Progress.read_chapter()
	expect(saved.stage == State.COMPLETE and saved.faction == faction and saved.position == entry, "original base checkpoint is saved once")
	expect("Joanne è in vacanza." in chapter.captions.line_label.text, "Joanne is still on vacation")
	var time: float = chapter.caption_time
	await tap(world.hud.mission_button().get_center(), 8)
	expect(chapter.caption_time < time and chapter.offer_step < 0, "another press does not reopen the response")
	expect(not is_instance_valid(chapter.base_arrival) and is_instance_valid(chapter.base_actor) and chapter.base_actor.visible and not world.control.blocked, "speaker stays visible during the farewell while the prompt and cue are removed")
	if not "--quit-during-farewell" in args:
		expect(await until(func(): return not is_instance_valid(chapter.base_actor), 330), "speaker cleanup happens only after the farewell ends")
		expect(not world.control.blocked and world.minimap.objective != chapter.pin, "farewell leaves free movement with no chapter objective")
	quit(failures)
