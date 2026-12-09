extends SceneTree
# Start from a persisted story checkpoint via the same _ready path as a real launch.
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
	var initial := Vector3(-1918, 1.55, -783)
	expect(Progress.save_chapter(State.RETURN,initial,&"",Progress.SAVE_PATH,1.22)==OK, "prepare a real persisted post-robbery checkpoint")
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
	expect(chapter.phase == State.RETURN, "reload resumes at return without repeating the encounter")
	expect(is_equal_approx(float(world.home_yaw),1.22) and is_equal_approx(float(world.hero.rotation.y),1.22), "reload preserves the saved facing direction")
	chapter.advance(.016,initial,true,false)
	expect("torna al motel" in chapter.captions.line_label.text.to_lower(), "reload reminds the player of the next story objective")
	expect(world.minimap.objective == chapter.pin, "reload restores the campaign marker")
	chapter.advance(6.0, initial, true, false)
	expect(chapter.caption_time == 0.0 and world.hud.mission_brief[0] == "Oasis Motel"
		and "Intervento filmato. Torna all’Oasis." in world.hud.mission_brief[1],
		"the return and the recording remain in the brief after the reload subtitle expires")
	chapter.line("Verifica metti in pausa.", "", 2.0, true)
	expect(chapter.photo.visible and chapter.captions.visible, "portrait and subtitle appear together")
	world.paused = true
	world.update_heist(.016)
	expect(not chapter.photo.visible and not chapter.captions.visible, "pause hides both story overlays")
	world.paused = false
	world.update_heist(.016)
	expect(chapter.photo.visible and chapter.captions.visible, "resume restores a still-active story overlay")
	chapter.advance(2.1,initial,true,false)
	expect(not chapter.photo.visible and not chapter.captions.visible, "both overlays expire together")
	chapter.phase = State.COMPLETE
	chapter.advance(.016,initial,true,false)
	expect(world.minimap.objective != chapter.pin, "chapter completion releases its map objective")
	world.queue_free()
	await process_frame
	print("CHAPTER_ONE_RELOAD_UI_TEST failures=",failures)
	quit(failures)
