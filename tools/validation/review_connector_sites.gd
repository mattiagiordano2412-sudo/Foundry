extends SceneTree

func _initialize() -> void:
	call_deferred(&"run")

func capture(output: String,name: String) -> void:
	for i in 4:
		await process_frame
		await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	var status := frame.save_png(output.path_join(name+".png"))
	if status!=OK:
		printerr("Capture failed: ",name," error=",status)
		quit(1)
	print("Captured ",name," draw calls: ",RenderingServer.viewport_get_render_info(root.get_viewport_rid(),RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE,RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME))

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size()<2:
		quit(1)
		return
	var output := args[0]
	var route_file := args[1]
	var authored := args.has("--variant")
	DirAccess.make_dir_recursive_absolute(output)
	root.size = Vector2i(1280,720)
	root.content_scale_size = Vector2i(1280,720)
	change_scene_to_file("res://scenes/island/unhinged.tscn")
	await scene_changed
	var scene := current_scene
	scene.settings.sound = false
	scene.hud.hide()
	scene.hero.hide()
	var land: Node3D = scene.island
	var sites: Array = []
	if authored:
		for site in land.get("connector_sites"):
			var center: Vector2 = site.center
			var entry: Vector2 = site.entry
			var camera_p := entry+entry.direction_to(center).orthogonal()*4.1
			sites.append([camera_p.x,camera_p.y,center.x,center.y])
		var writer := FileAccess.open(route_file,FileAccess.WRITE)
		if writer==null or sites.is_empty():
			quit(1)
			return
		writer.store_string(JSON.stringify(sites))
		writer.close()
	else:
		var result: Variant = JSON.parse_string(FileAccess.get_file_as_string(route_file))
		if not result is Array or result.is_empty():
			quit(1)
			return
		sites = result
	var camera := Camera3D.new()
	camera.far = 9500
	camera.fov = 52.0
	scene.add_child(camera)
	camera.make_current()
	for i in sites.size():
		var pair: Array = sites[i]
		var eye: Vector3 = land.at(Vector2(pair[0],pair[1]))+Vector3.UP*2.35
		var aim: Vector3 = land.at(Vector2(pair[2],pair[3]))+Vector3.UP*1.1
		camera.position = eye
		camera.look_at(aim)
		await capture(output,"stop_%02d" % (i+1))
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 2710.0
	camera.position = Vector3(0,2880,3900)
	camera.look_at(Vector3.ZERO)
	await capture(output,"overview")
	quit()
