extends SceneTree
# Archipelago integration smoke: uses real faction rooms from the installed game.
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
	chapter.find_bases()
	expect(chapter.bases.size() == 2, "both factions have usable interior room markers")
	if chapter.bases.size() != 2:
		quit(failures)
		return
	expect(chapter.bases[&"swan"].distance_to(chapter.bases[&"duke"]) > 100.0,"bases are distinct actual places")
	for key: StringName in [&"swan", &"duke"]:
		var motel: Vector3 = chapter.motel
		var base: Vector3 = chapter.bases[key]
		chapter.faction = &""
		chapter.caption_time = 0.0
		world.hero.reset_at(motel)
		expect(chapter.checkpoint(State.SWAN,motel), "checkpoint opens Rod's offer")
		chapter.advance(.016,motel,true,true)
		chapter.advance(5.0,motel,true,false)
		chapter.advance(5.0,motel,true,false)
		expect(chapter.phase == State.DUKE, "Swan precedes Duke")
		chapter.advance(.016,motel,true,true)
		chapter.advance(5.0,motel,true,false)
		chapter.advance(5.0,motel,true,false)
		expect(chapter.phase == State.CHOOSE and Progress.read_chapter().faction == &"", "second offer unlocks an unselected choice")
		chapter.advance(.016,motel,true,true)
		expect(is_instance_valid(chapter.chooser) and chapter.chooser.visible and world.control.blocked,"choice locks player input and shows both buttons")
		chapter.chooser.dismissed.emit()
		expect(not chapter.chooser.visible and not world.control.blocked and chapter.phase == State.CHOOSE,"back closes choice without selecting or blocking controls")
		chapter.advance(.016,motel,true,true)
		(chapter.chooser.button_swan if key == &"swan" else chapter.chooser.button_duke).pressed.emit()
		var saved := Progress.read_chapter()
		expect(saved.stage == State.BASE and saved.faction == key and not world.control.blocked,"choosing " + String(key) + " is saved and returns gameplay input")
		chapter.caption_time = 0.0
		chapter.advance(.016,base,true,true)
		chapter.advance(5.0,base + Vector3(12,0,0),true,false)
		expect(Progress.read_chapter().stage == State.BASE, "walking away does not silently finish the faction conversation")
		chapter.advance(.016,base,true,true)
		chapter.advance(5.0,base,true,false)
		saved = Progress.read_chapter()
		expect(saved.stage == State.COMPLETE and saved.position == base and saved.faction == key, "Joanne lead finishes at the chosen base")
		expect("vacanza" in chapter.captions.line_label.text.to_lower(),"Joanne lead is the vacation")
		expect(not chapter.advance(.016,base,true,false), "completed chapter releases HUD to free roam")
		if is_instance_valid(chapter.base_actor):
			chapter.base_actor.queue_free()
			chapter.base_actor = null
	world.queue_free()
	await process_frame
	print("CHAPTER_ONE_FACTIONS_TEST failures=",failures)
	quit(failures)
