extends SceneTree
# Without --capture-dir this also runs headless. Captures use one camera,
# one lighting rig and the same neutral Civilian.fit pose for every identity.
const Cast := preload("res://scripts/story/chapter_one_speaking_cast.gd")
var failures := 0

func _initialize() -> void: run.call_deferred()

func expect(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL "), label)
	failures += int(not ok)

func run() -> void:
	var output := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):
			output = arg.trim_prefix("--capture-dir=")
	root.size = Vector2i(640, 360)
	var stage := Node3D.new()
	root.add_child(stage)
	var camera := Camera3D.new()
	stage.add_child(camera)
	camera.position = Vector3(0, 1.19, 3.26)
	camera.fov = 33.0
	camera.look_at(Vector3(0, .96, 0))
	camera.current = true
	var ambience := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("#a2afb1")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#dee9ee")
	environment.ambient_light_energy = .67
	ambience.environment = environment
	stage.add_child(ambience)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-39, 31, 0)
	key.light_energy = .87
	stage.add_child(key)
	var ids := {}
	var meshes := {}
	for role: StringName in [&"swan", &"duke", &"recruiter"]:
		var actor := Cast.spawn(stage, Vector3.ZERO, role)
		actor.rotation.y = .20
		expect(not ids.has(actor.person.id), String(role) + " has a reserved unique ID")
		expect(not meshes.has(actor.body.mesh), String(role) + " has a distinct fitted body")
		ids[actor.person.id] = true
		meshes[actor.body.mesh] = true
		expect((actor.person.face in [2, 8]) == (role == &"swan") and actor.chest_follow.mesh == null,
			String(role) + " has the intended glasses and no bag")
		if role == &"swan":
			var again := Cast.spawn(stage, Vector3(10, 0, 0), role)
			expect(again.person == actor.person and again.body.mesh == actor.body.mesh and again.head_follow.mesh == actor.head_follow.mesh,
				"recreating Rod retains his profile and cached head and body")
			again.queue_free()
		if output != "":
			await RenderingServer.frame_post_draw
			await RenderingServer.frame_post_draw
			var path := output.path_join(String(role) + ".png")
			expect(root.get_texture().get_image().save_png(path) == OK, "saved " + path)
		actor.hide()
		actor.queue_free()
		await process_frame
	quit(failures)
