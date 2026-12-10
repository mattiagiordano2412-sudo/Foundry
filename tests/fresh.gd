extends SceneTree
const Progress = preload("res://scripts/story/prologue_progress.gd")

func _initialize() -> void:
	test.call_deferred()

func test() -> void:
	var autoload := root.get_node_or_null("DukeFirstJob")
	if not is_instance_valid(autoload):
		print("FAIL no packed Duke autoload")
		quit(1)
		return
	print("PASS packed Duke autoload exists")
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	for i in 950:
		if is_instance_valid(current_scene) and current_scene.scene_file_path == Progress.PROLOGUE:
			print("PASS fresh app follows original prologue")
			print("PASS version ",ProjectSettings.get_setting("application/config/version"))
			quit(0)
			return
		await physics_frame
	print("FAIL fresh boot did not reach prologue")
	quit(1)
