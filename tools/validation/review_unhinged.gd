extends SceneTree
## DISPLAY=:93 godot --path . --rendering-method gl_compatibility --audio-driver Dummy \
##   --script tools/validation/review_unhinged.gd -- --capture /absolute/output [--island-blockout]

const VIEWS := [
	["01-porto",Vector3(-174.9,1.87,-119.1),Vector3(-182.2,4.35,-89.1),56.0],
	["01b-nave",Vector3(-200,1.78,-72),Vector3(-215,4.0,-96),64.0],
	["02-foresta",Vector3(78.65,1.72,8.05),Vector3(102,2.72,-19),52.0],
	["03-citta-ricca",Vector3(-91.0,1.74,-64.45),Vector3(-62.5,3.2,-59.8),53.0],
	["04-officine",Vector3(-113.4,1.77,84.15),Vector3(-124.1,2.92,53.0),55.0],
	["05-spiaggia",Vector3(-13,1.30,-130.45),Vector3(-4,-.12,-159),53.0],
	["05b-passeggiata",Vector3(-23.3,1.77,-128.8),Vector3(-20.2,1.7,-151.4),56.0],
	["06-aerodromo",Vector3(48.8,1.79,-44.3),Vector3(57.7,4.7,-74.0),56.0],
	["07-deposito-sud",Vector3(-7,1.7,66),Vector3(-20,2.6,43),58.0],
	["08-piccola-citta",Vector3(76,1.72,124),Vector3(102,3.2,91),58.0],
	["08b-campanile",Vector3(87,1.73,74),Vector3(111,4.4,67),59.0],
]

const REGIONAL_VIEWS := [
	["01-porto",Vector3(-1654.9,3.27,-919.1),Vector3(-1662.2,5.75,-889.1),56.0],
	["02-foresta",Vector3(1185,7.2,-363),Vector3(1220,8,-544),53.0],
	["03-downtown",Vector3(-1204,3.2,-374),Vector3(-1160,8,-352),59.0],
	["04-collina",Vector3(-1466,70,727),Vector3(-1270,48,659),62.0],
	["05-spiaggia",Vector3(-235,2.1,-945),Vector3(-208,-.2,-986),57.0],
	["06-aerodromo",Vector3(658.8,39.79,-564.3),Vector3(667.7,42.7,-594),56.0],
	["07-deposito",Vector3(-459,3.1,571),Vector3(-472,4.0,547),58.0],
	["08-borgo",Vector3(748,3.25,261),Vector3(776,5.2,181),58.0],
	["11-marina",Vector3(1376,4.0,1057),Vector3(1265,12,855),63.0],
	["12-stadio",Vector3(300,3.2,690),Vector3(310,12,620),62.0],
	["13-canale",Vector3(-170,3.6,813),Vector3(-100,2,702),62.0],
	["14-foce",Vector3(-220,3.1,1190),Vector3(-159,2,1245),58.0],
]

func _initialize() -> void:
	call_deferred(&"capture")

func capture() -> void:
	var args := OS.get_cmdline_user_args()
	var output_index := args.find("--capture")+1
	if DisplayServer.get_name()=="headless" or output_index<=0 or output_index>=args.size():
		printerr("A display and --capture <absolute output path> are required.")
		quit(1)
		return
	var output := args[output_index]
	DirAccess.make_dir_recursive_absolute(output)
	root.size = Vector2i(1280,720)
	root.content_scale_size = Vector2i(1280,720)
	change_scene_to_file("res://scenes/island/unhinged.tscn")
	await scene_changed
	var scene := current_scene
	if not scene.island or not scene.fleet:
		printerr("Island failed to initialize")
		quit(1)
		return
	scene.hud.hide()
	scene.hero.hide()
	var view := Camera3D.new()
	view.far = 900 if scene.legacy_layout else 9500
	scene.add_child(view)
	view.make_current()
	for shot in (VIEWS if scene.legacy_layout else REGIONAL_VIEWS):
		view.position = shot[1]
		view.look_at(shot[2])
		view.fov = shot[3]
		await draw_frame()
		if not save_view(output,shot[0]):
			return
	view.projection = Camera3D.PROJECTION_ORTHOGONAL
	if scene.legacy_layout:
		view.size = 446.0
		view.position = Vector3(-11,435,-7)
		view.rotation_degrees = Vector3(-90,0,0)
	else:
		view.position = Vector3(0,2810,3800)
		view.look_at(Vector3(0,0,0))
		view.size = 2650
		for child in scene.island.get_children():
			if child is WorldEnvironment:
				child.environment.fog_enabled = false
	await draw_frame()
	if not save_view(output,"09-isola"):
		return
	scene.hud.show()
	scene.hero.show()
	scene.camera.camera.make_current()
	await draw_frame()
	if not save_view(output,"10-avvio"):
		return
	quit()

func draw_frame() -> void:
	for i in 3:
		await process_frame
		await RenderingServer.frame_post_draw

func save_view(output: String, filename: String) -> bool:
	var path := output.path_join(filename+".png")
	var frame := root.get_texture().get_image()
	if filename=="09-isola" and "--island-legacy" in OS.get_cmdline_user_args():
		var side := frame.get_height()
		frame = frame.get_region(Rect2i((frame.get_width()-side)/2,0,side,side))
	var result := frame.save_png(path)
	if result!=OK:
		printerr("Capture failed: ",path," (",result,")")
		quit(1)
		return false
	print("Captured ",path)
	return true
