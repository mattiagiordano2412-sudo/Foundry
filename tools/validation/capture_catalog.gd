extends SceneTree

var sandbox: Node3D
var actor: SandboxHero
var camera: Camera3D
var output := "/tmp/combat-catalog"
var only := ""

func _initialize() -> void:
	call_deferred(&"run")

func capture(name: StringName, facing: float, key: String, phase: float) -> void:
	await physics_frame
	actor.graph.pose.reset()
	actor.graph.clear()
	actor.graph.play(name,0,0)
	actor.graph.tick(actor.graph.duration*phase)
	actor.graph.pose.apply(1.0/60)
	actor.claws.sync_pose()
	var focus := actor.position+Vector3.UP*.88
	camera.global_position = focus+Vector3(sin(facing)*2.65,.53,cos(facing)*2.65)
	camera.look_at(focus)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg(output.path_join(String(name)+"-"+key+".jpg"),.94)

func run() -> void:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--capture="):
			output = argument.trim_prefix("--capture=")
		elif argument.begins_with("--clip="):
			only = argument.trim_prefix("--clip=")
	DirAccess.make_dir_recursive_absolute(output)
	sandbox = load("res://scenes/sandbox/sandbox.tscn").instantiate()
	root.add_child(sandbox)
	actor = sandbox.hero
	sandbox.hud.hide()
	sandbox.settings.effects = false
	camera = Camera3D.new()
	camera.fov = 49
	root.add_child(camera)
	camera.current = true
	await physics_frame
	await physics_frame
	actor.set_physics_process(false)
	for name in actor.combat.attacks:
		if not only.is_empty() and name!=only:
			continue
		var data: Dictionary = actor.combat.attacks[name]
		var sharp: bool = data.mode=="claw"
		actor.claws.state = ClawRig.State.EXTENDED if sharp else ClawRig.State.RETRACTED
		actor.claws.fraction = 1.0 if sharp else 0.0
		actor.position.y = .32 if data.context=="air" else .005
		var active: Array = data.impacts[0]
		var middle := (float(active[1])+float(active[2]))*.5
		await capture(name,0,"fronte",float(active[1])-.055)
		await capture(name,-PI*.5,"lato",middle)
		await capture(name,.79,"tre-quarti",float(data.impacts[-1][2])+.055)
	quit()
