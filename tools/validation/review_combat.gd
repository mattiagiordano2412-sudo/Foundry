extends SceneTree

var scene: Node3D
var actor: SandboxHero
var camera: Camera3D
var subject: SandboxDummy
var output := "/tmp/combat-review"
var index := 0
var beat := 0
var angle := -1.30
var base := false
var focus_z := 0.0

func _initialize() -> void:
	call_deferred(&"run")

func frames(count: int, record := true) -> void:
	for i in count:
		await physics_frame
		var focus := actor.global_position+Vector3.UP*.90+Vector3.BACK*focus_z
		camera.global_position = focus+Vector3(sin(angle)*2.95,.58,cos(angle)*2.95)
		camera.look_at(focus)
		beat += 1
		if record and beat%2==0:
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_jpg("%s/frame-%05d.jpg" % [output,index],.93)
			index += 1

func combo(count := 3) -> void:
	var start := beat
	if not base:
		actor.combat.route_index = 0
	for n in count:
		var old_id := actor.combat.strike_id
		scene.control.push(&"attack")
		for i in 55:
			await frames(1)
			if actor.combat.strike_id!=old_id:
				break
		if n<count-1:
			for i in 42:
				await frames(1)
				if actor.graph.action_time/maxf(actor.graph.duration,.01) >= (.79 if base else .43):
					break
	await frames(maxi(0,(142 if count==3 else 186)-(beat-start)))

func run() -> void:
	for item in OS.get_cmdline_user_args():
		if item.begins_with("--capture="):
			output = item.trim_prefix("--capture=")
	base = "--baseline" in OS.get_cmdline_user_args()
	DirAccess.make_dir_recursive_absolute(output)
	scene = load("res://scenes/sandbox/sandbox.tscn").instantiate()
	root.add_child(scene)
	actor = scene.hero
	scene.hud.hide()
	scene.settings.effects = false
	camera = Camera3D.new()
	root.add_child(camera)
	camera.current = true
	camera.fov = 49
	await frames(22,false)
	if "--long" in OS.get_cmdline_user_args() and not base:
		angle = -.71
		scene.control.push(&"claws")
		await frames(36)
		await combo(5)
		quit()
		return
	focus_z = .38
	await combo()
	angle = -.75
	scene.control.push(&"claws")
	await frames(38)
	await combo()
	angle = 1.12
	scene.spawner.spawn(1)
	subject = scene.spawner.enemies[0]
	subject.infinite = true
	subject.position = actor.position+Vector3(.1,0,.79)
	await frames(14)
	scene.control.push(&"attack")
	await frames(49)
	subject.receive_hit(8,Vector3(1,.15,4.7),subject.position+Vector3.UP*1.14,9900)
	await frames(127)
	quit()
