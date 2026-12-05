extends SceneTree
# Fixed world-space origins, targets and FOV for the before/after comparison.
const SHOTS := [
	["01-ovest",Vector3(-2220,1120,465),Vector3(-1245,12,-220),51.0],
	["02-downtown",Vector3(-1228,3.23,-266.0),Vector3(-1189,5.1,-261),63.0],
	["03-vicolo",Vector3(-1213,3.24,-256),Vector3(-1178,4.7,-260),65.0],
	["04-colline",Vector3(-1353,30.7,452),Vector3(-1270,26.8,508),55.0],
	["05-terrazze",Vector3(-1270,26.8,496),Vector3(-1296,26.0,502),64.0],
	["06-porto-accesso",Vector3(-1590,3.41,-897),Vector3(-1639,4.4,-901),61.0],
	["07-banchina",Vector3(-1654.7,3.38,-918.5),Vector3(-1669.3,6.4,-890.5),62.0],
]

func _initialize() -> void:
	capture.call_deferred()

func capture() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or DisplayServer.get_name()=="headless":
		quit(1)
		return
	var output := args[-1]
	DirAccess.make_dir_recursive_absolute(output)
	root.size = Vector2i(1280,720)
	root.content_scale_size = Vector2i(1280,720)
	Engine.max_fps = 12
	change_scene_to_file("res://scenes/island/unhinged.tscn")
	await scene_changed
	var arena := current_scene
	arena.hero.hide()
	arena.hud.hide()
	arena.fleet.set_physics_process(false)
	var weather: Node = arena.weather
	if weather:
		weather.set_process(false)
	if arena.day_night:
		arena.day_night.set_hour(11.25)
		arena.day_night.set_process(false)
	var view := Camera3D.new()
	view.far = 3700.0
	view.cull_mask = arena.camera.camera.cull_mask
	arena.add_child(view)
	view.make_current()
	var selected := OS.get_environment("FOUNDRY_WEST_SHOTS").split(",",false)
	for shot in SHOTS:
		if not selected.is_empty() and not shot[0] in selected:
			continue
		var eye: Vector3 = shot[1]
		var target: Vector3 = shot[2]
		view.position = eye
		view.look_at(target)
		view.fov = shot[3]
		for i in 2:
			await RenderingServer.frame_post_draw
		var filename := output.path_join(shot[0]+".png")
		if root.get_texture().get_image().save_png(filename)!=OK:
			printerr("Capture failed: ",filename)
			quit(1)
			return
		print("CAPTURE ",filename," ",eye," ",target)
	quit()
