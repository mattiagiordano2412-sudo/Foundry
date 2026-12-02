extends SceneTree

var sandbox: Node3D
var output := "/tmp/alpha-capture"
var tick := 0

func _initialize() -> void:
	call_deferred(&"run")

func frames(count: int, record := true) -> void:
	for i in count:
		await physics_frame
		if record and i%3==0:
			await RenderingServer.frame_post_draw
			var image := root.get_texture().get_image()
			image.resize(960,540,Image.INTERPOLATE_LANCZOS)
			image.save_jpg("%s/frame-%05d.jpg" % [output,tick],.88)
			tick += 1

func screenshot(label: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(output.path_join(label+".png"))

func run() -> void:
	var args := OS.get_cmdline_user_args()
	for argument in args:
		if argument.begins_with("--capture="):
			output = argument.trim_prefix("--capture=")
	DirAccess.make_dir_recursive_absolute(output)
	sandbox = load("res://scenes/sandbox/sandbox.tscn").instantiate()
	root.add_child(sandbox)
	await frames(19,false)
	await screenshot("sandbox")
	if "--single" in args:
		quit()
		return
	var hero: SandboxHero = sandbox.hero
	var control: SandboxInput = sandbox.control
	sandbox.spawner.clear()
	sandbox.camera.yaw = 1.24
	sandbox.camera.pitch = -.14
	await frames(42)
	control.stick = Vector2(-0.94,-0.34)
	await frames(72)
	control.touch_running = true
	await frames(73)
	control.stick = Vector2(.94,.34)
	await frames(43)
	control.stick = Vector2.ZERO
	control.touch_running = false
	await frames(31)
	control.push(&"jump")
	await frames(65)
	sandbox.reset_player()
	sandbox.camera.yaw = .72
	await frames(16)
	var dummy_count: int = sandbox.spawner.spawn(1)
	if dummy_count > 0:
		var enemy: SandboxDummy = sandbox.spawner.enemies[0]
		enemy.position = hero.position+Vector3(.08,0,.81)
	await frames(13)
	control.push(&"attack")
	await frames(39)
	control.push(&"claws")
	await frames(23)
	await screenshot("artigli")
	control.push(&"attack")
	await frames(43)
	if dummy_count > 0:
		var enemy: SandboxDummy = sandbox.spawner.enemies[0]
		enemy.infinite = true
		enemy.receive_hit(20,Vector3(1,.15,4.7),enemy.position+Vector3.UP*1.19,9999)
	await frames(202)
	sandbox.handle("admin")
	sandbox.handle("spawn:5")
	await frames(18,false)
	await screenshot("admin")
	quit()
