extends SceneTree
const Progress := preload("res://scripts/story/prologue_progress.gd")
const TEST_SAVE := "user://test_prologue_progress.cfg"
var failures:=0
func _initialize() -> void: run.call_deferred()
func check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ")+label)
	failures+=int(not ok)
func run() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE))
	check(Progress.launch_scene(TEST_SAVE)==Progress.PROLOGUE,"fresh save starts prologue")
	check(Progress.unlock_island(TEST_SAVE)==OK,"completion writes save")
	check(Progress.launch_scene(TEST_SAVE)==Progress.WORLD,"fresh read enters the unified island")
	check(Progress.unlock_island(TEST_SAVE)==OK,"replaying does not clear saved progress")
	check(ProjectSettings.get_setting("application/run/main_scene")=="res://scenes/story/story_boot.tscn","app starts via the progress router")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE))
	quit(failures)
