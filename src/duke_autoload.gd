extends Node
## Install the Duke extension for each real island instance.
const Progress = preload("res://scripts/story/prologue_progress.gd")
const Mission = preload("res://scripts/story/duke_first_job.gd")

func _ready() -> void:
	get_tree().scene_changed.connect(attach_duke)

func attach_duke() -> void:
	var island := get_tree().current_scene
	if not is_instance_valid(island) or island.scene_file_path != Progress.WORLD:
		return
	for i in 900:
		if not is_instance_valid(island) or get_tree().current_scene != island:
			return
		if not island.scene_initializing and is_instance_valid(island.chapter):
			break
		await get_tree().physics_frame
	if island.scene_initializing or not is_instance_valid(island.chapter) or island.has_node("Incarico di Duke"):
		return
	var extension := Mission.new()
	extension.name = "Incarico di Duke"
	island.add_child(extension)
	extension.install(island)
