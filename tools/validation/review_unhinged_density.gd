extends SceneTree

const VIEWS := [
	["01-piazza",Vector3(-1194.3,3.24,-328.8),Vector3(-1168,5.84,-335),60.0],
	["02-vicolo",Vector3(-451.4,3.18,606.7),Vector3(-451.5,3.8,571),61.0],
	["03-porto",Vector3(-1654.9,3.27,-919.1),Vector3(-1662.2,5.75,-889.1),56.0],
	["04-hangar-radar",Vector3(658.8,39.79,-564.3),Vector3(676,46,-594),63.0],
	["05-ponte-cascata",Vector3(1110.65,3.12,-273.95),Vector3(1134,4.12,-301),52.0],
	["06-discesa-spiaggia",Vector3(-237.3,2.64,-926.0),Vector3(-221,-1.35,-985),62.0],
]

func _initialize() -> void:
	call_deferred(&"shoot")

func shoot() -> void:
	var output := OS.get_cmdline_user_args()[-1]
	DirAccess.make_dir_recursive_absolute(output)
	root.size = Vector2i(1280,720)
	root.content_scale_size = Vector2i(1280,720)
	change_scene_to_file("res://scenes/island/unhinged.tscn")
	await scene_changed
	var arena := current_scene
	arena.hero.hide()
	arena.hud.hide()
	var view := Camera3D.new()
	view.far = 1400
	arena.add_child(view)
	view.make_current()
	for shot in VIEWS:
		view.position = shot[1]
		view.look_at(shot[2])
		view.fov = shot[3]
		await draw(output,shot[0])
	view.far = 9200
	view.projection = Camera3D.PROJECTION_ORTHOGONAL
	view.position = Vector3(0,3200,3600)
	view.look_at(Vector3.ZERO)
	view.size = 2710
	for node in arena.island.get_children():
		if node is WorldEnvironment:
			node.environment.fog_enabled = false
	await draw(output,"07-panoramica")
	quit()

func draw(output: String, name_value: String) -> void:
	for i in 2:
		await RenderingServer.frame_post_draw
	var filename := output.path_join(name_value+".png")
	if root.get_texture().get_image().save_png(filename)!=OK:
		printerr("Capture failed: ",filename)
		quit(1)
	print(filename)
