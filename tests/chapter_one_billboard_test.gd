extends SceneTree
# Tests the reveal checkpoint using the campaign scene, not the rooftop fight.
const Progress := preload("res://scripts/story/prologue_progress.gd")
const State := Progress.Chapter
var failures := 0

func _initialize() -> void: run.call_deferred()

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
	if not is_instance_valid(chapter):
		expect(false, "chapter is installed")
		quit(failures)
		return
	var position: Vector3 = chapter.arrival.global_position
	expect(not chapter.mark_task_force_crash(position), "crash from freight arrival cannot skip the motel and the van")
	expect(chapter.checkpoint(State.VAN,position), "checkpoint at van")
	expect(chapter.mark_task_force_crash(position) and Progress.read_chapter().stage == State.CRASH, "crash checkpoint is separate from recognizing Joanne")
	chapter.advance(.016, position + Vector3(15,0,0), true, true)
	expect(chapter.phase == State.CRASH and is_instance_valid(chapter.billboard), "distant input cannot trigger the reveal")
	var board: Node3D = chapter.billboard
	var damaged_parts := board.get_child_count()
	var damaged_panel: Transform3D = board.panel.transform
	board.impact()
	expect(board.damaged and board.panel.rotation.z < -.10, "recreated board restores visible damage immediately")
	expect(board.get_child_count() == damaged_parts and board.panel.transform == damaged_panel, "restoring damage does not animate or duplicate effects")
	var text_found := false
	for label: Label3D in chapter.billboard.find_children("*","Label3D",true,false):
		if label.text == "MAXICORP":
			text_found = true
	expect(text_found, "in-world billboard has canonical brand")
	chapter.advance(.016, position, true, true)
	expect(Progress.read_chapter().stage == State.ROBBERY, "inspecting billboard opens the later shop encounter")
	expect(chapter.photo.visible and "Joanne" in chapter.captions.line_label.text, "visual photo and canonical link are shown together")
	world.queue_free()
	await process_frame
	print("CHAPTER_ONE_BILLBOARD_TEST failures=",failures)
	quit(failures)
