extends SceneTree
const Progress := preload("res://scripts/story/prologue_progress.gd")
func _initialize() -> void: run.call_deferred()
func run() -> void:
	var profile := ConfigFile.new()
	if FileAccess.file_exists(Progress.SAVE_PATH) or Progress.unlock_island() != OK or profile.load(Progress.SAVE_PATH) != OK or profile.has_section("chapter_one"):
		quit(1)
		return
	print("PASS original build 130 saves the prologue without chapter data")
	profile.set_value("story", "qa_migration_sentinel", "untouched")
	quit(profile.save(Progress.SAVE_PATH))
