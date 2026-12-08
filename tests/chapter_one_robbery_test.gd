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
		encounter.phase = Encounter.Phase.INTERVENE
		encounter.finish(lethal)
		chapter.advance(.016,entry,true,false)
		expect(Progress.read_chapter().stage == State.RETURN, "intervention outcome saves return: lethal="+str(lethal))
		chapter.advance(.016,motel,true,true)
		expect(Progress.read_chapter().stage == State.SWAN, "motel return saves the first faction offer")
	world.queue_free()
	await process_frame
	print("CHAPTER_ONE_ROBBERY_TEST failures=",failures)
	quit(failures)
