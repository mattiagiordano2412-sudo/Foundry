extends SceneTree
# Fixed lenses compare the same actual world locations. Any adaptive view uses
# the *after* coordinates for both sides, not different framing.
const HOOD := "res://scenes/hood/pine_creek_hood.tscn"
const METRO := "res://scenes/island/unhinged.tscn"
const SHOTS := [
	[HOOD,"01-hood-botteghe",Vector3(-65.55,2.55,-73.50),Vector3(-72.72,2.10,-76.55),64.0,11.0],
	[HOOD,"02-hood-campetto",Vector3(-72.8,2.9,-51.8),Vector3(-80.3,1.66,-59.6),69.0,15.0],
	[HOOD,"03-hood-giardino",Vector3(-127.5,3.8,-59.1),Vector3(-135.6,1.52,-53.05),63.0,16.0],
	[HOOD,"04-hood-officine",Vector3(-128.55,2.82,-73.40),Vector3(-137.25,2.30,-77.73),61.0,17.0],
	[HOOD,"13-ponte",Vector3(-21.8,2.98,-68.56),Vector3(-33.04,1.87,-70.0),67.0,11.0],
	[HOOD,"05-pine-fuel",Vector3(8.15,2.40,-13.55),Vector3(17.2,1.95,-20.3),67.0,8.5],
	[HOOD,"06-pine-sentiero",Vector3(32.4,2.46,-5.24),Vector3(45.29,1.88,-4.73),64.0,12.0],
	[HOOD,"07-pine-lago",Vector3(75.31,5.64,20.0),Vector3(61.65,.56,11.95),68.0,16.0],
	[HOOD,"16-hood-case",Vector3(-99.93,3.52,-71.22),Vector3(-107.75,2.81,-77.12),64.0,12.1],
	[HOOD,"11-hood-piazzetta",Vector3(-150.71,3.25,-51.83),Vector3(-154.70,1.35,-46.83),65.0,12.0],
	[METRO,"08-metro-marina",Vector3(1256,5.0,1108),Vector3(1210,3.90,1096),58.0,15.0],
	[METRO,"12-metro-collegamento",Vector3(1295,6.1,1140),Vector3(1302,2.4,1149),65.0,12.0],
	[METRO,"15-metro-giardini",Vector3(1322,6.1,1140),Vector3(1311,2.4,1136),63.0,12.0],
	[METRO,"14-metro-valle",Vector3(-345.40,6.42,759.74),Vector3(-361.72,2.40,751.30),67.0,15.0],
	[METRO,"09-metro-mercato",Vector3(-1400.3,3.42,-251.85),Vector3(-1406.17,2.65,-270.12),66.0,11.5],
	[METRO,"10-metro-marina-notte",Vector3(1256,5.0,1108),Vector3(1210,3.90,1096),58.0,21.5],
]
var done := 0

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var args := OS.get_cmdline_user_args()
	var folder := args[0]
	var camera_path := args[1]
	var before := "--baseline" in args
	DirAccess.make_dir_recursive_absolute(folder)
	var cameras := {}
	if before:
		cameras = JSON.parse_string(FileAccess.get_file_as_string(camera_path))
	root.content_scale_size = Vector2i(1050,590)
	root.size = Vector2i(1050,590)
	RenderingServer.render_loop_enabled = false
	for shot: Array in SHOTS:
		if not current_scene or current_scene.scene_file_path!=shot[0]:
			change_scene_to_file(shot[0])
			await scene_changed
		var scene := current_scene
		scene.settings.sound = false
		scene.hud.hide()
		scene.hero.hide()
		scene.civilians.clock_rate = 0.0
		scene.day_night.set_hour(shot[5])
		var camera := Camera3D.new()
		scene.stage.add_child(camera)
		var eye: Vector3 = shot[2]
		var focus: Vector3 = shot[3]
		if before:
			var known: Array = cameras[shot[1]]
			eye = Vector3(known[0],known[1],known[2])
			focus = Vector3(known[3],known[4],known[5])
		else:
			if shot[1] in ["08-metro-marina","10-metro-marina-notte"]:
				for special in ["MARINA CLUB","CAFFE DEL MOLO","NOLEGGIO TAVOLE"]:
					for landmark: Dictionary in scene.island.inventory:
						if landmark.name==special:
							var base: Vector3 = landmark.position
							eye = base+Vector3(-10.2,4.35,12.15)
							focus = base+Vector3(0,1.8,-2.14)
							break
					if focus!=shot[3]:
						break
			if shot[1]=="12-metro-collegamento":
				var layer: Node = scene.island.get_node("Metropoli_District_Atelier")
				var paths: Array = layer.get_meta("marina_links",[])
				if paths.size()>1:
					var path: PackedVector2Array = paths[1]
					var a := path[path.size()-mini(4,path.size())]
					var b := path[0]
					var turn := a.direction_to(b).orthogonal()
					eye = Vector3(a.x+turn.x*2.6,4.85,a.y+turn.y*2.6)
					focus = Vector3(b.x,2.55,b.y)
			if shot[1]=="15-metro-giardini":
				var layer: Node = scene.island.get_node("Metropoli_District_Atelier")
				var garden: PackedVector2Array = layer.get_meta("tide_garden_link",PackedVector2Array())
				if garden.size()>7:
					var b := garden[0]
					var a := garden[mini(garden.size()-1,11)]
					var turn := a.direction_to(b).orthogonal()
					eye = Vector3(a.x+turn.x*2.7,5.75,a.y+turn.y*2.7)
					focus = Vector3(b.x,2.46,b.y)
			cameras[shot[1]] = [eye.x,eye.y,eye.z,focus.x,focus.y,focus.z]
		var q := Vector2(focus.x,focus.z)
		var terrain: Node3D = scene.civilians.terrain
		var base_y := 0.0
		if terrain.has_method("ground"):
			base_y = float(terrain.ground(q))
		scene.hero.reset_at(Vector3(q.x,base_y+.23,q.y))
		camera.global_position = eye
		camera.look_at(focus)
		camera.fov = float(shot[4])
		camera.far = 1500.0
		camera.make_current()
		for n in 28:
			await physics_frame
		RenderingServer.render_loop_enabled = true
		for n in 3:
			await RenderingServer.frame_post_draw
		var capture := root.get_texture().get_image()
		RenderingServer.render_loop_enabled = false
		var output := folder.path_join(String(shot[1])+".png")
		if capture.save_png(output)==OK:
			done += 1
		camera.queue_free()
		await physics_frame
	if not before:
		var file := FileAccess.open(camera_path,FileAccess.WRITE)
		file.store_string(JSON.stringify(cameras))
		file.close()
	print("MAJOR_REVIEW images=",done)
	quit(0 if done==SHOTS.size() else 1)
