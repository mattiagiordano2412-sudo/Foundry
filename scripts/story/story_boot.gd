extends Node
const Options := preload("res://scripts/ui/game_options.gd")
const IslandLoading := preload("res://scripts/story/island_loading.gd")
const Progress := preload("res://scripts/story/prologue_progress.gd")

func _ready() -> void:
	Options.apply_volume(Options.volume())
	if Progress.launch_scene()==Progress.WORLD:
		IslandLoading.open(get_tree())
	else:
		get_tree().call_deferred(&"change_scene_to_file",Progress.PROLOGUE)
