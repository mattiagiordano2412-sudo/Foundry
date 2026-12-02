extends "res://scripts/sandbox.gd"

const Map := preload("res://scripts/forest_town/town_geometry.gd")

func _ready() -> void:
	home = Vector3(1.0,.035,-36)
	home_yaw = .07
	spawn_limit = Rect2(-39,-45,78,90)
	initial_training = 0
	super._ready()

func build_arena() -> void:
	stage.name = "ForestTownStage"
	stage.set_meta(&"ground_navigation_only",true)
	var map := Map.new()
	map.name = "TownKit"
	stage.add_child(map)
	main_light = map.build(settings.low_power)
