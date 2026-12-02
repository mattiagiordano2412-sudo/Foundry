extends SceneTree

const POSES := [
	[&"idle_neutral",.43,0.0], [&"unarmed_cross_right",.48,0.0], [&"unarmed_overhand",.52,0.0],
	[&"claw_diagonal_left",.43,0.0], [&"claw_heavy_attack",.51,0.0], [&"run_cycle",.27,0.0],
	[&"jump_land_hard",.25,0.0], [&"claw_spinning_attack",.45,0.0]]
const ANGLES := {"right":-PI*.5,"left":PI*.5,"back-quarter":PI*.77}
const SEQUENCES: Array[StringName] = [&"unarmed_cross_right",&"claw_heavy_attack",&"run_cycle",&"jump_land_hard"]
var sandbox: Node3D
var actor: SandboxHero
var camera: Camera3D
var out := "/tmp/alpha-profile"

func _initialize() -> void:
	call_deferred(&"run")

func photograph(label: String, angle: float, sequence := false) -> void:
	var focus := actor.position+Vector3.UP*.87
	camera.global_position = focus+Vector3(sin(angle)*2.64,.13,cos(angle)*2.64)
	camera.look_at(focus)
	await RenderingServer.frame_post_draw
	var snapshot := root.get_texture().get_image()
	if sequence:
		snapshot.save_jpg(out.path_join(label+".jpg"),.93)
	else:
		snapshot.save_png(out.path_join(label+".png"))

func prepare(clip: StringName) -> void:
	var sharp := String(clip).begins_with("claw_")
	actor.claws.state = ClawRig.State.EXTENDED if sharp else ClawRig.State.RETRACTED
	actor.claws.fraction = 1.0 if sharp else 0.0
	actor.graph.pose.reset()
	actor.graph.clear()
	actor.graph.play(clip,0,0)

func pose_at(delta: float) -> void:
	actor.graph.tick(delta)
	actor.graph.pose.apply(delta)
	actor.claws.sync_pose()

func run() -> void:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--capture="):
			out = argument.trim_prefix("--capture=")
	DirAccess.make_dir_recursive_absolute(out)
	sandbox = load("res://scenes/sandbox/sandbox.tscn").instantiate()
	root.add_child(sandbox)
	actor = sandbox.hero
	sandbox.hud.hide()
	sandbox.settings.sound = false
	camera = Camera3D.new()
	camera.fov = 49
	root.add_child(camera)
	camera.current = true
	await physics_frame
	await physics_frame
	actor.set_physics_process(false)
	var world := sandbox.stage.find_children("*","WorldEnvironment",false,false)[0] as WorldEnvironment
	world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.environment.ambient_light_color = Color("cbd7e8")
	world.environment.ambient_light_energy = .34
	var lights: Array[Node] = sandbox.stage.find_children("*","DirectionalLight3D",false,false)
	var sun := lights[0] as DirectionalLight3D
	sun.light_energy = .43
	sun.rotation_degrees = Vector3(-42,-53,0)
	(lights[1] as DirectionalLight3D).light_energy = .18
	if "--sequences" in OS.get_cmdline_user_args():
		actor.position.y = .005
		for clip in SEQUENCES:
			for view in ANGLES:
				prepare(clip)
				var directory := "%s-%s" % [clip,view]
				DirAccess.make_dir_recursive_absolute(out.path_join(directory))
				var end := ceili(actor.graph.duration*60)
				for i in end:
					pose_at(0 if i==0 else 1.0/60)
					await photograph(directory.path_join("frame-%04d" % i),ANGLES[view],true)
		quit()
		return
	for row in POSES:
		await physics_frame
		var clip: StringName = row[0]
		actor.position.y = .005+float(row[2])
		prepare(clip)
		pose_at(actor.graph.duration*float(row[1]))
		for view in ANGLES:
			await photograph("%s-%s" % [clip,view],ANGLES[view])
	quit()
