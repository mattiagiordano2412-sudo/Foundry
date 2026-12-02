extends "res://scripts/sandbox.gd"

const Map := preload("res://scripts/forest_town/town_geometry.gd")
const Waves := preload("res://scripts/forest_town/waves.gd")
var waves := Waves.new()

func _ready() -> void:
	home = Vector3(1.0,.035,-36)
	home_yaw = .07
	spawn_limit = Rect2(-39,-45,78,90)
	initial_training = 0
	alternative_scene = "res://scenes/sandbox/sandbox.tscn"
	super._ready()
	hud.map_heading = "PINE CREEK  /  BETA"
	hud.subheading.text = "Pine Creek in pausa"
	var map_button := hud.pause_content.get_child(2).get_child(0) as Button
	map_button.text = "Vai all’arena di prova"
	if admin_enabled:
		hud.row(hud.development_content,[["Avvia / ferma ondate","town_waves"]])
	waves.spawner = spawner
	stage.add_child(waves)
	if "--empty" not in OS.get_cmdline_user_args():
		commands.append("town_occupants")

func build_arena() -> void:
	stage.name = "ForestTownStage"
	stage.set_meta(&"ground_navigation_only",true)
	var map := Map.new()
	map.name = "TownKit"
	stage.add_child(map)
	main_light = map.build(settings.low_power)

func _process(delta: float) -> void:
	super._process(delta)
	var status := ""
	if waves.active:
		if waves.number==0 or (waves.remaining_load==0 and waves.alive()==0):
			status = "PROSSIMA ONDATA  %02d" % (waves.number+1)
		else:
			status = "ONDATA  %02d  ·  %d RIMASTI" % [waves.number,waves.alive()+waves.remaining_load]
	if status!=hud.wave_status:
		hud.wave_status = status
		hud.queue_redraw()

func handle(cmd: String) -> void:
	match cmd:
		"town_occupants":
			populate()
			return
		"town_waves":
			if admin_enabled and admin:
				waves.start()
			return
		"reset","remove":
			waves.stop()
	super.handle(cmd)
	if cmd=="reset" and "--empty" not in OS.get_cmdline_user_args():
		populate()

func populate() -> void:
	spawner.spawn(1,&"guard",&"guard",Vector3(7,0,-12.1),Vector3.BACK)
	spawner.spawn(1,&"coward",&"civilian",Vector3(-11.5,0,-11),Vector3.BACK)
	spawner.spawn(1,&"guard_armed",&"guard",Vector3(-21,0,24),Vector3.RIGHT)
