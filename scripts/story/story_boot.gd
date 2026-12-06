extends Node
const Progress := preload("res://scripts/story/prologue_progress.gd")

func _ready() -> void:
	get_tree().call_deferred(&"change_scene_to_file",Progress.launch_scene())
