extends SceneTree
const Progress := preload("res://scripts/story/prologue_progress.gd")
const State := Progress.Chapter
var failures := 0
func _initialize() -> void: run.call_deferred()
func expect(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL "), label)
	failures += int(not ok)
func run() -> void:
	var args := OS.get_cmdline_user_args()
	if "--seed-old" in args:
		expect(not FileAccess.file_exists(Progress.SAVE_PATH), "old profile starts empty")
		expect(Progress.unlock_island() == OK, "build 130 records finished prologue")
		var profile := ConfigFile.new()
		expect(profile.load(Progress.SAVE_PATH) == OK and not profile.has_section("chapter_one"), "build 130 profile has no chapter section")
		profile.set_value("story", "qa_migration_sentinel", "untouched")
		expect(profile.save(Progress.SAVE_PATH) == OK, "legacy field saved for preservation check")
		quit(failures)
		return
	var clean := "--clean" in args
	var scene := Progress.launch_scene()
	expect(scene == (Progress.PROLOGUE if clean else Progress.WORLD), "fresh player starts at prologue; old finished profile loads Archipelago")
	var world: Node = load(scene).instantiate()
	root.add_child(world)
	current_scene = world
	for k in 6:
		await physics_frame
	if clean:
		expect(not FileAccess.file_exists(Progress.SAVE_PATH), "new install was not automatically marked finished")
	else:
		var chapter: Node3D = world.chapter
		expect(is_instance_valid(chapter) and chapter.phase == State.TRAIN, "legacy player starts the new chapter at the freight exit")
		if is_instance_valid(chapter):
			world.hero.reset_at(chapter.arrival.global_position + Vector3.UP * .1)
			for k in 12:
				await physics_frame
			expect(Progress.read_chapter().stage == State.MOTEL, "first live story checkpoint advances to motel")
			var config := ConfigFile.new()
			expect(config.load(Progress.SAVE_PATH) == OK and config.get_value("story", "island_unlocked", false) and config.get_value("story", "qa_migration_sentinel", "") == "untouched", "chapter checkpoint preserves the prior prologue and unrelated legacy data")
	world.queue_free()
	await process_frame
	quit(failures)
