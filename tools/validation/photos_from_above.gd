extends SceneTree

const TAKES := [
	["res://scenes/hood/pine_creek_hood.tscn","pine-creek-hood",Vector2(-48,-53),280.0,230.0],
	["res://scenes/island/unhinged.tscn","metropoli",Vector2(0,0),4100.0,1050.0],
	["res://scenes/island/unhinged.tscn","marina",Vector2(1268,1097),465.0,350.0],
]
var shots := 0

func _initialize() -> void:
	run.call_deferred()

func reveal(node: Node) -> void:
	for child in node.get_children():
		if child is GeometryInstance3D:
			child.visibility_range_begin = 0.0
			child.visibility_range_end = 0.0
			child.lod_bias = 1.15
		reveal(child)

func run() -> void:
	var output := OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(output)
	root.content_scale_size = Vector2i(1680,1420)
	root.size = Vector2i(1680,1420)
	RenderingServer.render_loop_enabled = false
	for take: Array in TAKES:
		if current_scene==null or current_scene.scene_file_path!=take[0]:
			change_scene_to_file(take[0])
			await scene_changed
		var world := current_scene
		world.settings.sound = false
		world.hud.hide()
		world.hero.hide()
		if is_instance_valid(world.civilians):
			world.civilians.clock_rate = 0.0
		world.day_night.set_hour(13.45)
		world.day_night.set_process(false)
		world.day_night.environment.fog_enabled = false
		var source: Node = world.town_map if take[1]=="pine-creek-hood" else world.island
		reveal(source)
		var center: Vector2 = take[2]
		var cam := Camera3D.new()
		world.stage.add_child(cam)
		cam.projection = Camera3D.PROJECTION_ORTHOGONAL
		cam.keep_aspect = Camera3D.KEEP_WIDTH
		cam.size = float(take[3])
		cam.near = .08
		cam.far = 6000.0
		cam.global_position = Vector3(center.x,float(take[4]),center.y)
		cam.look_at(Vector3(center.x,0,center.y),Vector3.FORWARD)
		cam.make_current()
		for n in 14:
			await physics_frame
		RenderingServer.render_loop_enabled = true
		for n in 4:
			await RenderingServer.frame_post_draw
		var data := root.get_texture().get_image()
		RenderingServer.render_loop_enabled = false
		if data.save_png(output.path_join(take[1]+".png"))==OK:
			shots += 1
			print("AERIAL_FRAME ",take[1]," ",data.get_width(),"x",data.get_height())
		cam.queue_free()
		await physics_frame
	print("AERIAL_DONE ",shots)
	quit(0 if shots==TAKES.size() else 1)
