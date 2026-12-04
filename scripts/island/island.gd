extends "res://scripts/sandbox.gd"

const Districts := preload("res://scripts/island/streetscape.gd")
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
var mobile_profile := false
var previous_fps: int
var previous_scale: float
var previous_msaa: Viewport.MSAA
var previous_lod_threshold: float

func _ready() -> void:
	mobile_profile = OS.has_feature("mobile") or "--island-mobile" in OS.get_cmdline_user_args()
	previous_fps = Engine.max_fps
	previous_scale = get_viewport().scaling_3d_scale
	previous_msaa = get_viewport().msaa_3d
	previous_lod_threshold = get_viewport().mesh_lod_threshold
	if mobile_profile:
		settings = settings.duplicate()
		settings.low_power = true
	home = Vector3(-106.3,.10,-33.5)
	home_yaw = PI
	initial_training = 0
	spawn_limit = Rect2(-133,-98,103,114)
	alternative_scene = "res://scenes/hood/pine_creek_hood.tscn"
	hud.map_heading = "UNHINGED"
	hud.alternate_map_title = "Pine Creek e Hood"
	super._ready()
	apply_power_mode()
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
	stage.set_meta(&"async_navigation_bake",true)
	island = Districts.new()
	island.name = "Districts"
	island.lean_rendering = mobile_profile
	stage.add_child(island)
	island.detailed = not "--island-blockout" in OS.get_cmdline_user_args()
	main_light = island.build_world()
	island.assemble()

func apply_power_mode() -> void:
	var reduced := settings.low_power
	Engine.max_fps = 30 if reduced else 60
	get_viewport().scaling_3d_scale = .76 if reduced else 1.0
	get_viewport().msaa_3d = Viewport.MSAA_DISABLED if reduced else previous_msaa
	get_viewport().mesh_lod_threshold = 3.0 if reduced else previous_lod_threshold
	RenderingServer.directional_shadow_atlas_set_size(1024 if reduced else 2048,true)
	main_light.directional_shadow_max_distance = 31.0 if reduced else 108.0
	main_light.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL if reduced else DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	if is_instance_valid(camera.camera):
		camera.camera.far = 325.0 if reduced else 560.0

func _exit_tree() -> void:
	if not is_inside_tree():
		return
	Engine.max_fps = previous_fps
	get_viewport().scaling_3d_scale = previous_scale
	get_viewport().msaa_3d = previous_msaa
	get_viewport().mesh_lod_threshold = previous_lod_threshold
	RenderingServer.directional_shadow_atlas_set_size(int(ProjectSettings.get_setting("rendering/lights_and_shadows/directional_shadow/size")),true)

func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if not paused and fleet and not fleet.active and hero.position.y < island.SEA_LEVEL-.05:
		reset_player()

func reset_player() -> void:
	if fleet:
		fleet.leave_to(home)
	super.reset_player()
