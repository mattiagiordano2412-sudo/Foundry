extends SceneTree
# Contract test for the hand-off from story objectives to the existing encounter.
# The separate shop_robbery_test covers suspect movement and the player's QTE.
const Progress := preload("res://scripts/story/prologue_progress.gd")
const State := Progress.Chapter
const Encounter := preload("res://scripts/missions/shop_robbery.gd")
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func expect(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	failures += int(not ok)

func run() -> void:
	if FileAccess.file_exists(Progress.SAVE_PATH):
		expect(false, "isolated, clean campaign save")
		quit(failures)
		return
	expect(Progress.unlock_island() == OK, "prologue unlocked")
	var world: Node = load(Progress.WORLD).instantiate()
	world.settings = world.settings.duplicate()
	world.settings.sound = false
	root.add_child(world)
	current_scene = world
	for k in 6:
		await physics_frame
	var chapter: Node3D = world.chapter
	var encounter: Node3D = world.shop_robbery
	if not is_instance_valid(chapter) or not is_instance_valid(encounter):
		expect(false, "island launch resolves campaign and robbery scenes")
		quit(failures)
		return
	var entry: Vector3 = encounter.world_point(&"entry")
	var motel: Vector3 = chapter.motel
	if not motel.is_finite():
		expect(false, "motel position is usable")
		quit(failures)
		return
	expect(chapter.checkpoint(State.ROBBERY,entry), "checkpoint opens story robbery")
	chapter.advance(.016,entry + Vector3(15,0,0),true,true)
	expect(not chapter.robbery_started, "distant input cannot trigger the store encounter")
	chapter.advance(.016,entry,false,true)
	expect(not chapter.robbery_started, "a driver cannot trigger the story encounter")
	for lethal: bool in [false,true]:
		encounter.phase = Encounter.Phase.DORMANT
		expect(chapter.checkpoint(State.ROBBERY,entry), "story encounter checkpoint remains reachable")
		expect(chapter.advance(.016,entry,true,true) and chapter.robbery_started, "nearby interaction opens encounter")
		expect(not chapter.advance(.016,entry,true,false), "existing world retains control of cinematic and QTE")
		encounter.advance(1.2, encounter.world_point(&"counter"))
		expect(encounter.phase == Encounter.Phase.INTERVENE and encounter.witness.current_clip == &"film", "witness records the common moment before either outcome")
		world.settings.sound = lethal
		encounter.finish(lethal)
		chapter.advance(.016,entry,true,false)
		expect(Progress.read_chapter().stage == State.RETURN, "intervention outcome saves return: lethal="+str(lethal))
		var response: Node3D = chapter.police_arrival
		expect(is_instance_valid(response) and response.stop_at.distance_to(entry) < 10.0, "local response stays at the installed shop")
		expect(response.lamps.size() == 2 and response.lamps[0].light_energy > response.lamps[1].light_energy, "response starts with visible emergency lights")
		var audio: Array[Node] = response.find_children("*", "AudioStreamPlayer3D", false, false)
		expect(audio.size() == int(lethal) and (not lethal or audio[0].playing), "spatial siren respects campaign sound settings")
		expect(not world.control.blocked and response.find_children("*", "CollisionObject3D", true, false).is_empty(), "response leaves controls and shop exit unobstructed")
		print("POLICE_RESPONSE curb=", response.stop_at, " entry=", entry, " visual_sedan=", response.lenses.size() == 2)
		if lethal:
			world.hero.reset_at(entry + Vector3.UP * .1)
			# Face the exit, then use the real desktop movement input.
			var exit_direction: Vector3 = encounter.global_basis.z
			world.camera.reset_shot(entry + Vector3.UP * world.camera.target_height, atan2(-exit_direction.x, -exit_direction.z), -.21)
			var start: Vector3 = world.hero.global_position
			var walk := InputEventKey.new()
			walk.physical_keycode = KEY_W
			walk.pressed = true
			Input.parse_input_event(walk)
			for k in 26:
				await physics_frame
			walk = InputEventKey.new()
			walk.physical_keycode = KEY_W
			Input.parse_input_event(walk)
			var displacement: Vector3 = world.hero.global_position - start
			expect(displacement.slide(Vector3.UP).length() > .35, "real movement input works while the response runs")
			expect(response.elapsed >= .24 and not is_equal_approx(response.lamps[1].light_energy, response.lamps[0].light_energy), "response lights alternate during gameplay")
		chapter.advance(.016,motel,true,true)
		expect(not is_instance_valid(chapter.police_arrival), "departing for the motel clears the response")
		expect(Progress.read_chapter().stage == State.SWAN, "motel return saves the first faction offer")
	world.queue_free()
	await process_frame
	print("CHAPTER_ONE_ROBBERY_TEST failures=",failures)
	quit(failures)
