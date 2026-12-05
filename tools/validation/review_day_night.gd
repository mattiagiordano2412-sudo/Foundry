extends SceneTree
const Cycle := preload("res://scripts/graphics/day_night.gd")
const HOURS: Array[float] = [6.25,12.0,19.25,23.0]
const NAMES := ["alba","giorno","tramonto","notte"]
var directory := ""
var written := 0

func _initialize() -> void:
	run.call_deferred()

func capture(key: String,path: String,p: Vector3,d: Vector3) -> void:
	change_scene_to_file(path)
	await scene_changed
	var scene := current_scene
	scene.hud.hide()
	scene.hero.hide()
	scene.settings.sound = false
	scene.civilians.clock_rate = 0.0
	scene.hero.reset_at(p-Vector3.UP*2.35)
	var camera := Camera3D.new()
	scene.stage.add_child(camera)
	camera.global_position = p
	camera.look_at(p+d)
	camera.fov = 70.0
	camera.far = 1300.0
	camera.make_current()
	for i in HOURS.size():
		var cycle: Cycle = scene.day_night
		cycle.set_hour(HOURS[i])
		for j in 17:
			await physics_frame
		RenderingServer.render_loop_enabled = true
		for j in 3:
			await RenderingServer.frame_post_draw
		var frame := root.get_texture().get_image()
		RenderingServer.render_loop_enabled = false
		var file := directory.path_join(key+"-"+NAMES[i]+".png")
		if frame.save_png(file)==OK:
			written += 1
		print("SKY_FRAME ",key," ",HOURS[i]," ambient=",cycle.environment.ambient_light_energy," key=",cycle.key.light_energy)

func run() -> void:
	directory = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(directory)
	root.size = Vector2i(1050,590)
	root.content_scale_size = Vector2i(1050,590)
	RenderingServer.render_loop_enabled = false
	await capture("pine","res://scenes/hood/pine_creek_hood.tscn",Vector3(6.2,2.38,-13.6),Vector3(10,.9,-7.2))
	await capture("metro","res://scenes/island/unhinged.tscn",Vector3(1262,4.35,1110),Vector3(-19,2.9,4))
	print("SKY_REVIEW frames=",written)
	quit(0 if written==8 else 1)
