extends SceneTree

const Progress = preload("res://scripts/story/prologue_progress.gd")
const Mission = preload("duke_mission.gd")

func _initialize() -> void:
	start_world.call_deferred()

func start_world() -> void:
	var error := change_scene_to_file(Progress.WORLD)
	if error != OK:
		push_error("Impossibile aprire la scena originale di Unhinged: " + error_string(error))
		quit(1)
		return
	await scene_changed
	var island := current_scene
	var extension := Mission.new()
	extension.name = "Incarico di Duke"
	island.add_child(extension)
	extension.install(island)
