extends SceneTree
## DISPLAY=:93 godot --path . --rendering-method gl_compatibility --audio-driver Dummy \
##   --script tools/validation/review_unhinged.gd -- --capture /absolute/output [--island-blockout]

const VIEWS := [
	["01-porto",Vector3(-172.7,1.90,-115.3),Vector3(-187.0,7.4,-85.6),61.0],
	["01b-nave",Vector3(-200,1.78,-72),Vector3(-215,4.0,-96),64.0],
	["02-foresta",Vector3(77.70,1.73,8.45),Vector3(102,2.7,-20),50.0],
	["03-citta-ricca",Vector3(-85.6,1.76,-55.60),Vector3(-61.8,3.9,-59.2),60.0],
	["04-officine",Vector3(-114.8,1.77,82.1),Vector3(-121.3,3.15,53.0),55.0],
	["05-spiaggia",Vector3(-13.0,1.57,-129.3),Vector3(-12.2,.12,-159.0),60.0],
	["05b-passeggiata",Vector3(-23.3,1.77,-128.8),Vector3(-20.2,1.7,-151.4),56.0],
	["06-aerodromo",Vector3(48.9,1.81,-44.3),Vector3(59.4,6.22,-76.0),57.0],
	["07-deposito-sud",Vector3(-7,1.7,66),Vector3(-20,2.6,43),58.0],
	["08-piccola-citta",Vector3(76,1.72,124),Vector3(102,3.2,91),58.0],
	["08b-campanile",Vector3(87,1.73,74),Vector3(111,4.4,67),59.0],
]

# Street-level views away from the six reference compositions. Y is height above terrain.
const ROUTE_VIEWS := [
	["11-centro-viale-nord",Vector3(-100.0,1.78,-99.0),Vector3(-100.3,4.8,-60.0),59.0],
	["12-centro-viale-sud",Vector3(-101.1,1.79,-18.0),Vector3(-104.0,5.1,-54.0),60.0],
	["13-centro-via-est",Vector3(34.15,1.77,-68.5),Vector3(25.0,3.5,-41.0),58.0],
	["14-porto-raccordo-ovest",Vector3(-155.4,1.73,-48.0),Vector3(-151.9,2.6,-21.0),59.0],
	["15-raccordo-officine",Vector3(-62.0,1.74,22.0),Vector3(-29.0,2.87,23.5),62.0],
	["16-base-e-bosco",Vector3(66.0,1.78,26.0),Vector3(94.0,2.5,26.0),61.0],
	["17-piccola-citta-costa",Vector3(65.3,1.78,129.0),Vector3(95.0,2.6,132.0),61.0],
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
	var overview := "--overview-only" in args
	var six := "--six" in args
	var routes := "--routes" in args
	var wanted := ""
	var shot_index := args.find("--shot") + 1
	if shot_index > 0 and shot_index < args.size():
		wanted = args[shot_index]
	DirAccess.make_dir_recursive_absolute(output)
	root.size = Vector2i(1280,720)
	root.content_scale_size = Vector2i(1280,720)
	change_scene_to_file("res://scenes/island/unhinged_compact.tscn" if routes else "res://scenes/island/unhinged.tscn")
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
	for shot in (ROUTE_VIEWS if routes else (VIEWS if scene.legacy_layout else REGIONAL_VIEWS)):
		if overview or (not wanted.is_empty() and wanted!=shot[0]) or (six and shot[0] not in ["01-porto","02-foresta","03-citta-ricca","04-officine","05-spiaggia","06-aerodromo"]):
			continue
		var camera_point: Vector3 = shot[1]
		var target: Vector3 = shot[2]
		if routes:
			camera_point.y += scene.island.ground(Vector2(camera_point.x,camera_point.z))
			target.y += scene.island.ground(Vector2(target.x,target.z))
		view.position = camera_point
		view.look_at(target)
		view.fov = shot[3]
		await draw_frame()
		print("Render ",shot[0],": ",RenderingServer.viewport_get_render_info(root.get_viewport_rid(),RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE,RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)," draw calls")
		if not save_view(output,shot[0]):
			return
	if not wanted.is_empty():
		quit()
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
	if overview or six or routes:
		quit()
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
