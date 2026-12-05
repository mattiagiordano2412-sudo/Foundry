extends SceneTree

const SHOTS := [
	[19,"pine-fuel",&"pine_fuel",Vector2(15.15,-22.2),Vector3(-3.85,2.1,3.8)],
	[22,"hood-shops",&"hood_shops",Vector2(-71,-77.85),Vector3(3.0,2.2,4.0)],
	[23,"hood-court",&"hood_court",Vector2(-77.35,-52.25),Vector3(4.5,2.4,-3.15)],
	[24,"hood-workshop",&"hood_workshop",Vector2(-112.1,-77.4),Vector3(3.1,2.2,4.15)],
	[1,"metro-market",&"metro_market",Vector2(-1410,-252),Vector3(3.8,2.3,4.0)],
	[2,"metropoli-marina",&"marina",Vector2(1220,1121),Vector3(-4.2,2.35,4.0)],
]
var written := 0

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var args := OS.get_cmdline_user_args()
	var out := args[0]
	var coordinates := args[1]
	var baseline := "--baseline" in args
	DirAccess.make_dir_recursive_absolute(out)
	root.size = Vector2i(1050,590)
	root.content_scale_size = Vector2i(1050,590)
	RenderingServer.render_loop_enabled = false
	var cameras := {}
	if baseline:
		cameras = JSON.parse_string(FileAccess.get_file_as_string(coordinates))
	for entry: Array in SHOTS:
		var file := "res://scenes/hood/pine_creek_hood.tscn" if int(entry[0])>=19 else "res://scenes/island/unhinged.tscn"
		if not current_scene or current_scene.scene_file_path!=file:
			change_scene_to_file(file)
			await scene_changed
		var scene := current_scene
		scene.settings.sound = false
		scene.hud.hide()
		scene.hero.hide()
		scene.civilians.clock_rate = 0.0
		scene.day_night.set_hour(12)
		var pin: Vector2 = entry[3]
		var terrain: Node3D = scene.civilians.terrain
		var y := 0.0
		if terrain.has_method("ground"):
			y = float(terrain.ground(pin))
		scene.hero.reset_at(Vector3(pin.x,y+.105,pin.y))
		for i in 75:
			await physics_frame
		var camera := Camera3D.new()
		scene.stage.add_child(camera)
		var focus := Vector3.ZERO
		var center := Vector3.ZERO
		var delta: Vector3 = entry[4]
		if baseline:
			var values: Array = cameras[entry[1]]
			center = Vector3(values[0],values[1],values[2])
			focus = Vector3(values[3],values[4],values[5])
		else:
			var points: Array[Vector3] = []
			for item in scene.civilians.local_props.placed:
				if item.site==entry[2]:
					points.append(item.position)
			var region := Vector3(pin.x,y,pin.y)
			for p in points:
				focus += p
			focus = focus / points.size() if not points.is_empty() else region
			center = focus+delta
			focus.y += .48
			cameras[entry[1]] = [center.x,center.y,center.z,focus.x,focus.y,focus.z]
		camera.global_position = center
		camera.look_at(focus)
		camera.fov = 63.0
		camera.make_current()
		RenderingServer.render_loop_enabled = true
		for i in 4:
			await RenderingServer.frame_post_draw
		var frame := root.get_texture().get_image()
		RenderingServer.render_loop_enabled = false
		if frame.save_png(out.path_join(String(entry[1])+".png"))==OK:
			written += 1
		camera.queue_free()
		await physics_frame
	if not baseline:
		var file := FileAccess.open(coordinates,FileAccess.WRITE)
		file.store_string(JSON.stringify(cameras))
		file.close()
	print("PROPS_REVIEW images=",written)
	quit(0 if written==6 else 1)
