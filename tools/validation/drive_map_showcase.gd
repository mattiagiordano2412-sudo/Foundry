extends SceneTree
# Cinematic camera taken live from the actual game. The companion traversal
# test uses the real hero and touch input; this film uses predetermined lenses.
const MAP_TOWN := "res://scenes/hood/pine_creek_hood.tscn"
const MAP_METRO := "res://scenes/island/unhinged.tscn"
const TAKE_FRAMES := 20
const SHOTS := [
	[MAP_TOWN,"bridge",Vector3(-19.6,2.59,-69.84),Vector3(-32.8,2.44,-70.13),Vector3(-40.2,2.99,-70.02),12.8],
	[MAP_TOWN,"plaza",Vector3(-152.62,2.22,-51.09),Vector3(-153.92,2.40,-47.85),Vector3(-155.52,1.56,-46.68),15.2],
	[MAP_TOWN,"lake",Vector3(76.16,4.41,19.77),Vector3(74.93,4.81,15.77),Vector3(61.30,.53,11.06),15.9],
	[MAP_METRO,"transit",Vector3(-343.71,4.32,760.10),Vector3(-352.02,4.04,756.81),Vector3(-362.67,2.59,747.82),16.7],
	[MAP_METRO,"marina",Vector3(1286.22,5.08,1154.17),Vector3(1296.80,4.23,1157.97),Vector3(1301.91,2.5,1149.0),18.9],
	[MAP_METRO,"garden",Vector3(1311,4.35,1132),Vector3(1319,3.8,1132),Vector3(1322,2.4,1133),15.8],
]
var images := 0

func _initialize() -> void:
	run.call_deferred()

func capture_playable_crossing(folder: String) -> void:
	var scene := current_scene
	scene.settings.sound = false
	scene.control.desktop = false
	scene.civilians.clock_rate = 0.0
	scene.day_night.set_hour(14.25)
	scene.hero.reset_at(Vector3(-20.70,.22,-70.0))
	scene.camera.yaw = -PI*.5
	scene.camera.pitch = -.10
	scene.camera.distance = 4.12
	scene.camera.follow_heading = false
	scene.camera.camera.make_current()
	scene.hud.hide()
	scene.hero.show()
	var sequence := folder.path_join("touch")
	DirAccess.make_dir_recursive_absolute(sequence)
	for n in 26:
		await physics_frame
	var goal := Vector3(-42.0,.07,-70.0)
	for i in 36:
		for j in 12:
			var heading: Vector3 = (goal-scene.hero.global_position).rotated(Vector3.UP,-float(scene.camera.yaw))
			scene.control.stick = -Vector2(heading.x,heading.z).normalized()
			await physics_frame
		RenderingServer.render_loop_enabled = true
		await RenderingServer.frame_post_draw
		var data := root.get_texture().get_image()
		RenderingServer.render_loop_enabled = false
		if data.save_png(sequence.path_join("%02d.png"%i))==OK:
			images += 1
	scene.control.stick = Vector2.ZERO
	print("MAP_SHOWCASE touch travelled=",snappedf(absf(scene.hero.global_position.x+20.70),.01),"m")

func run() -> void:
	var folder := OS.get_cmdline_user_args()[0]
	root.content_scale_size = Vector2i(700,394)
	root.size = Vector2i(700,394)
	RenderingServer.render_loop_enabled = false
	change_scene_to_file(MAP_TOWN)
	await scene_changed
	await capture_playable_crossing(folder)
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
		var target: Vector3 = shot[4]
		var first: Vector3 = shot[2]
		var last: Vector3 = shot[3]
		if shot[1]=="garden":
			var atelier: Node = scene.island.get_node("Metropoli_District_Atelier")
			var track: PackedVector2Array = atelier.get_meta("tide_garden_link",PackedVector2Array())
			if track.size()>12:
				var entry := track[mini(15,track.size()-1)]
				var move_to := track[mini(7,track.size()-1)]
				var next_point := track[0]
				var side := entry.direction_to(next_point).orthogonal()
				first = Vector3(entry.x+side.x*1.52,4.18,entry.y+side.y*1.52)
				last = Vector3(move_to.x+side.x*1.41,3.43,move_to.y+side.y*1.41)
				target = Vector3(next_point.x,2.6,next_point.y)
		var terrain: Node3D = scene.civilians.terrain
		var ground := 0.0
		if terrain.has_method("ground"):
			ground = float(terrain.ground(Vector2(target.x,target.z)))
		scene.hero.reset_at(Vector3(target.x,ground+.12,target.z))
		var eye := Camera3D.new()
		scene.stage.add_child(eye)
		eye.far = 900
		eye.fov = 64
		eye.global_position = first
		eye.look_at(eye.global_position+(eye.global_position-target).normalized())
		eye.make_current()
		scene.civilians.warm = true
		var sequence := folder.path_join(shot[1])
		DirAccess.make_dir_recursive_absolute(sequence)
		for warmup in 77:
			await physics_frame
		eye.look_at(target)
		RenderingServer.render_loop_enabled = true
		await RenderingServer.frame_post_draw
		RenderingServer.render_loop_enabled = false
		for i in TAKE_FRAMES:
			var progress := smoothstep(0.0,1.0,float(i)/float(TAKE_FRAMES-1))
			eye.global_position = first.lerp(last,progress)
			eye.look_at(target)
			if shot[1]=="marina":
				scene.day_night.set_hour(lerpf(18.9,22.0,progress))
			for j in 3:
				await physics_frame
			RenderingServer.render_loop_enabled = true
			await RenderingServer.frame_post_draw
			var data := root.get_texture().get_image()
			RenderingServer.render_loop_enabled = false
			if data.save_png(sequence.path_join("%02d.png"%i))==OK:
				images += 1
		eye.queue_free()
		await physics_frame
	print("MAP_SHOWCASE frames=",images)
	quit(0 if images==SHOTS.size()*TAKE_FRAMES+36 else 1)
