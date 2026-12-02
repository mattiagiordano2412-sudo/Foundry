extends SceneTree

var town: Node
var destination := "/tmp/forest-capture"

func _initialize() -> void:
	call_deferred(&"run")

func frames(count: int) -> void:
	for i in count:
		await physics_frame

func shot(name: String, p: Vector3, yaw: float, pitch := -.16, distance := 4.15) -> void:
	town.hero.reset_at(p)
	town.hero.rotation.y = yaw
	town.camera.yaw = yaw
	town.camera.pitch = pitch
	town.camera.distance = distance
	town.camera.global_position = p + Vector3.UP*1.13
	await frames(9)
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var path := destination.path_join(name+".png")
	print("CAPTURE ",path," result=",image.save_png(path))

func run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--output="):
			destination = arg.trim_prefix("--output=")
	DirAccess.make_dir_recursive_absolute(destination)
	change_scene_to_file("res://scenes/forest_town/forest_town.tscn")
	await scene_changed
	town = current_scene
	await frames(14)
	await shot("01-ingresso",town.home,town.home_yaw)
	await shot("02-distributore",Vector3(5.2,.035,-27.5),.67,-.17)
	await shot("03-cabine",Vector3(-10.2,.035,-9.6),-2.63,-.17)
	await shot("04-bosco",Vector3(-30.8,.035,-8.8),.05,-.13)
	await shot("05-scala-giocatore",Vector3(10.2,.035,-24.4),.84,-.04,2.4)
	quit()
