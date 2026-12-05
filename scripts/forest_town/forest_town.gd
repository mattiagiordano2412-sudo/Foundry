extends "res://scripts/sandbox.gd"

const Map := preload("res://scripts/forest_town/town_geometry.gd")
const Minimap := preload("res://scripts/hood/minimap.gd")
const Garage := preload("res://scripts/vehicles/fleet.gd")
const Waves := preload("res://scripts/forest_town/waves.gd")
const DayNight := preload("res://scripts/graphics/day_night.gd")
const Population := preload("res://scripts/civilians/population.gd")
@export var hood_open := false
var waves := Waves.new()
var town_map: Node3D
var fleet: Garage
var civilians: Population
var day_night: DayNight

func _ready() -> void:
	home = Vector3(1.0,.035,32) if hood_open else Vector3(1.0,.035,-36)
	home_yaw = PI-.06 if hood_open else .07
	spawn_limit = Rect2(-39,-45,78,90)
	initial_training = 0
	alternative_scene = "res://scenes/sandbox/sandbox.tscn"
	hud.map_heading = "PINE CREEK + HOOD  /  BETA" if hood_open else "PINE CREEK  /  BETA"
	hud.alternate_map_title = "Vai all’arena di prova"
	super._ready()
	apply_town_render_profile()
	if hood_open:
		Minimap.new().install(hero,hud,town_map)
		fleet = Garage.new()
		fleet.name = "Fleet"
		stage.add_child(fleet)
		fleet.install(town_map,hero,camera,hud,control)
	hud.subheading.text = "Pine Creek e Hood in pausa" if hood_open else "Pine Creek in pausa"
	if admin_enabled:
		hud.row(hud.development_content,[["Avvia / ferma ondate","town_waves"]])
	waves.spawner = spawner
	stage.add_child(waves)
	if "--empty" not in OS.get_cmdline_user_args():
		civilians = Population.new()
		stage.add_child(civilians)
		civilians.install(&"pine",hero,fleet,town_map,settings.low_power or OS.has_feature("mobile") or "--island-mobile" in OS.get_cmdline_user_args(),hood_open)
		hud.civilian_horn = fleet!=null
		commands.append("town_occupants")

	day_night = DayNight.new()
	stage.add_child(day_night)
	day_night.install(town_map,main_light,hero,civilians,settings.low_power or OS.has_feature("mobile") or "--island-mobile" in OS.get_cmdline_user_args())

func build_arena() -> void:
	stage.name = "ForestTownStage"
	stage.set_meta(&"ground_navigation_only",true)
	town_map = Map.new()
	town_map.name = "TownKit"
	town_map.hood_open = hood_open
	stage.add_child(town_map)
	main_light = town_map.build(settings.low_power)

func wave_status() -> String:
	if not waves.active:
		return super.wave_status()
	if waves.number==0 or (waves.remaining_load==0 and waves.alive()==0):
		return "PROSSIMA ONDATA  %02d" % (waves.number+1)
	return "ONDATA  %02d  ·  %d RIMASTI" % [waves.number,waves.alive()+waves.remaining_load]

func handle(cmd: String) -> void:
	match cmd:
		"town_occupants":
			populate()
			return
		"town_waves":
			if admin_enabled and admin:
				stop_waves()
				waves.start()
			return
		"reset","remove":
			waves.stop()
		"waves_start","waves_stop":
			if admin_enabled and admin:
				waves.stop()
	super.handle(cmd)
	if cmd=="power":
		apply_town_render_profile()
	if cmd=="reset" and "--empty" not in OS.get_cmdline_user_args():
		populate()

func reset_player() -> void:
	if fleet:
		fleet.leave_to(home)
	super.reset_player()

func populate() -> void:
	spawner.spawn(1,&"guard",&"guard",Vector3(7,0,-12.1),Vector3.BACK)
	spawner.spawn(1,&"coward",&"civilian",Vector3(-11.5,0,-11),Vector3.BACK)
	spawner.spawn(1,&"guard_armed",&"guard",Vector3(-21,0,24),Vector3.RIGHT)

func apply_town_render_profile() -> void:
	# The town draws a larger landscape than the arena. Use a smaller atlas
	# and one cascade in the reduced profile to keep shadow fill bounded.
	RenderingServer.directional_shadow_atlas_set_size(1024 if settings.low_power else 2048,true)
	main_light.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL if settings.low_power else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	get_viewport().msaa_3d = Viewport.MSAA_DISABLED if settings.low_power else Viewport.MSAA_2X

func _exit_tree() -> void:
	var shadow_size := int(ProjectSettings.get_setting("rendering/lights_and_shadows/directional_shadow/size"))
	RenderingServer.directional_shadow_atlas_set_size(shadow_size,true)
	get_viewport().msaa_3d = int(ProjectSettings.get_setting("rendering/anti_aliasing/quality/msaa_3d")) as Viewport.MSAA
	get_viewport().scaling_3d_scale = 1.0
	Engine.max_fps = 0

