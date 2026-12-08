extends SceneTree
const Progress := preload("res://scripts/story/prologue_progress.gd")
const State := Progress.Chapter
const SAVE := "user://chapter_one_save_test.cfg"
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func expect(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	failures += int(not ok)

func run() -> void:
	var position := Vector3(3.0, 4.0, 5.0)
	expect(Progress.save_chapter(State.CHOOSE,position,&"",SAVE)==OK, "pre-choice checkpoint can be reached without assigning faction")
	expect(Progress.save_chapter(State.BASE,position,&"",SAVE)!=OK, "unassigned faction cannot reach the base")
	expect(Progress.read_chapter(SAVE).stage==State.CHOOSE, "invalid write leaves checkpoint intact")
	for target: StringName in [&"swan",&"duke"]:
		expect(Progress.save_chapter(State.BASE,position,target,SAVE)==OK, "base saved for "+String(target))
		var loaded := Progress.read_chapter(SAVE)
		expect(loaded.stage==State.BASE and loaded.position==position and loaded.faction==target, "relaunch retains selected faction and position")
		expect(Progress.launch_scene(SAVE)==Progress.WORLD, "selected faction never replays prologue")
	var invalid := ConfigFile.new()
	invalid.set_value("story","island_unlocked",true)
	invalid.set_value("chapter_one","stage",State.COMPLETE)
	invalid.set_value("chapter_one","position",position)
	invalid.set_value("chapter_one","faction","bad_value")
	expect(invalid.save(SAVE)==OK and Progress.read_chapter(SAVE).stage==State.CHOOSE, "damaged faction save recovers to choice instead of freezing")
	invalid.set_value("chapter_one","position","bad_value")
	expect(invalid.save(SAVE)==OK and Progress.read_chapter(SAVE).stage==State.TRAIN, "malformed location recovers to train, not prologue")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	quit(failures)
