extends SceneTree

var sandbox: Node3D
var actor: SandboxHero
var dummy: SandboxDummy
var control: SandboxInput
var view: Camera3D
var output := "/tmp/alpha-motion"
var segment := ""
var take := 0
var frame := 0
var log_file: FileAccess
var rig: Skeleton3D
var foot_bones: Array[int] = []
var pelvis_index := -1
var chest_index := -1
var yaw := 0.0
var capture_images := false

func _initialize() -> void:
	call_deferred(&"run")

func frames(count: int, label: String, angle: float, record := true) -> void:
	segment = label
	yaw = angle
	for i in count:
		await physics_frame
		if not record:
			continue
		update_shot()
		sample_motion()
		if capture_images and i%2 == 0:
			await RenderingServer.frame_post_draw
			var image := root.get_texture().get_image()
			image.save_jpg("%s/frame-%05d.jpg" % [output,take],.95)
			take += 1

func update_shot() -> void:
	var focus := actor.global_position+Vector3.UP*.89
	if is_instance_valid(dummy):
		var other := dummy.ragdoll.bodies[0].global_position if dummy.ragdoll.running else dummy.global_position
		var distance := (other-actor.global_position)*Vector3(1,0,1)
		focus += distance.limit_length(2.6)*.41
	view.global_position = focus + Vector3(sin(yaw)*2.65,.53,cos(yaw)*2.65)
	view.look_at(focus)

func sample_motion() -> void:
	var left := point(foot_bones[0])
	var right := point(foot_bones[1])
	var hips := point(pelvis_index)
	var torso := rig.get_bone_global_pose(chest_index).basis
	var player := actor.global_position
	log_file.store_csv_line(PackedStringArray([segment,str(frame),str(actor.graph.gait_phase),str(actor.graph.run_mix),
		str(actor.graph.speed_blend),str(actor.rotation.y),str(player.x),str(player.y),str(player.z),
		str(left.x),str(left.y),str(left.z),str(right.x),str(right.y),str(right.z),
		str(hips.x),str(hips.y),str(hips.z),str(torso.y.x),str(torso.y.z)]))
	frame += 1

func point(index: int) -> Vector3:
	return rig.to_global(rig.get_bone_global_pose(index).origin)

func run() -> void:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--capture="):
			output = argument.trim_prefix("--capture=")
	capture_images = DisplayServer.get_name() != "headless"
	DirAccess.make_dir_recursive_absolute(output)
	sandbox = load("res://scenes/sandbox/sandbox.tscn").instantiate()
	root.add_child(sandbox)
	actor = sandbox.hero
	control = sandbox.control
	sandbox.hud.hide()
	rig = actor.graph.skeleton
	for name in [&"Foot_L",&"Foot_R"]:
		foot_bones.append(rig.find_bone(name))
	pelvis_index = rig.find_bone(&"Pelvis")
	chest_index = rig.find_bone(&"Chest")
	view = Camera3D.new()
	view.fov = 49
	root.add_child(view)
	view.current = true
	log_file = FileAccess.open(output.path_join("motion.csv"),FileAccess.WRITE)
	log_file.store_line("segment,frame,phase,run_mix,speed,yaw,actor_x,actor_y,actor_z,left_x,left_y,left_z,right_x,right_y,right_z,hips_x,hips_y,hips_z,chest_roll,chest_pitch")
	await frames(24,"",1.20,false)

	control.stick = Vector2.UP
	await frames(86,"walk",1.35)
	control.touch_running = true
	await frames(90,"run",1.35)
	control.stick = Vector2.DOWN
	await frames(50,"turn",1.35)
	control.stick = Vector2.ZERO
	control.touch_running = false
	await frames(34,"stop",1.35)
	control.push(&"jump")
	await frames(62,"jump",1.78)

	sandbox.reset_player()
	if sandbox.spawner.spawn(1) > 0:
		dummy = sandbox.spawner.enemies[0]
		dummy.position = actor.position + Vector3(.10,0,.70)
		dummy.infinite = true
	await frames(24,"combat_idle",-1.02)
	control.push(&"attack")
	await frames(40,"punch",-1.02)
	control.push(&"claws")
	await frames(24,"claws",-1.02)
	control.push(&"attack")
	await frames(43,"slash",-1.02)
	if dummy:
		dummy.receive_hit(19.0,Vector3(.32,.23,4.7),dummy.position+Vector3.UP*1.18,993)
	await frames(148,"recover",-1.02)
	log_file.close()
	quit()
