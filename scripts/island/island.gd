extends "res://scripts/sandbox.gd"

const Districts := preload("res://scripts/island/districts.gd")
const Garage := preload("res://scripts/vehicles/fleet.gd")
const IslandMap := preload("res://scripts/island/minimap.gd")

# Positions are metres. The final coordinate is the parked heading in radians.
const PARKING: Array[Vector4] = [
	Vector4(75,.0,114,0), Vector4(53,.08,-54,-.54),
	Vector4(100,.107,116,PI), Vector4(-27,.08,34,PI*.5),
	Vector4(-116.9,.08,62.2,.28), Vector4(-141,0,96,0),
	Vector4(-68,.09,-57.7,PI*.5), Vector4(-83,0,60,PI),
	Vector4(-89,0,80,0), Vector4(-11,.08,61,PI*.5),
	Vector4(-104,0,-34,PI), Vector4(-95,0,-85,0),
	Vector4(-175.55,.215,-95.7,PI), Vector4(-18,0,-114,PI*.5),
	Vector4(71,.0,13,PI*.5),
]

var island: Districts
var fleet: Garage

func _ready() -> void:
	home = Vector3(-106.3,.10,-33.5)
	home_yaw = PI
	initial_training = 0
	spawn_limit = Rect2(-133,-98,103,114)
	alternative_scene = "res://scenes/hood/pine_creek_hood.tscn"
	hud.map_heading = "UNHINGED"
	hud.alternate_map_title = "Pine Creek e Hood"
	super._ready()
	camera.camera.far = 560.0
	fleet = Garage.new()
	fleet.name = "Fleet"
	stage.add_child(fleet)
	fleet.surface_map.record_features(island.map_features)
	fleet.install_at(PARKING,hero,camera,hud,control)
	var map := IslandMap.new()
	hud.add_child(map)
	map.setup(island,hero,hud)
	hud.subheading.text = "Isola in pausa"

func build_arena() -> void:
	stage.name = "IslandStage"
	stage.set_meta(&"ground_navigation_only",true)
	island = Districts.new()
	island.name = "Districts"
	stage.add_child(island)
	island.detailed = not "--island-blockout" in OS.get_cmdline_user_args()
	main_light = island.build_world()
	island.assemble()

func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if not paused and fleet and not fleet.active and hero.position.y < island.SEA_LEVEL-.05:
		reset_player()

func reset_player() -> void:
	if fleet and fleet.active:
		fleet.leave_to(home)
	super.reset_player()
