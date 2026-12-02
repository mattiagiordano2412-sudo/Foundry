extends SceneTree

var arena: Node3D
var actor: SandboxHero
var camera: Camera3D
var rig: Skeleton3D
var target: SandboxDummy
var out := "/tmp/alpha04-review"
var camera_mode := "side"
var scenario := "gait"
var shot := 0
var tick := 0
var log_file: FileAccess
var capture := false
var joints: Array[int] = []
var upper_joints: Array[int] = []
var sample_stride := 3
var show_axes := false

func _initialize() -> void:
	call_deferred(&"run")

func frames(count: int, segment: String) -> void:
	for i in count:
		await physics_frame
		if segment.is_empty():
			continue
		var focus := actor.global_position+Vector3.UP*.87
		var yaw := -PI*.5
		match camera_mode:
			"front": yaw = 0.0
			"quarter": yaw = -.74
			"back": yaw = PI*.85
		var distance := 2.63
		if scenario=="hands":
			focus.y = actor.global_position.y+.94
			distance = 2.18
		if is_instance_valid(target) and (segment in ["reaction","recovery"] or segment.begins_with("npc_")):
			var center := target.ragdoll.bodies[0].global_position if target.ragdoll.running else target.global_position
			focus = center+Vector3.UP*(.33 if target.ragdoll.running else .84)
			if segment.begins_with("npc_"):
				yaw += target.rotation.y
		if camera_mode!="game":
			camera.global_position = focus+Vector3(sin(yaw)*distance,.22,cos(yaw)*distance)
			camera.look_at(focus)
		var values := PackedStringArray([segment,str(tick),str(actor.graph.current),str(actor.graph.gait_phase),
			str(actor.quad_active),str(actor.get_real_velocity().length()),str(actor.claws.fraction)])
		var base := actor.global_position
		for point in [base, rig.to_global(rig.get_bone_global_pose(joints[0]).origin),
				rig.to_global(rig.get_bone_global_pose(joints[1]).origin),rig.to_global(rig.get_bone_global_pose(joints[2]).origin),
				rig.to_global(rig.get_bone_global_pose(joints[3]).origin),rig.to_global(rig.get_bone_global_pose(joints[4]).origin),
				rig.to_global(rig.get_bone_global_pose(joints[5]).origin),rig.to_global(rig.get_bone_global_pose(joints[6]).origin)]:
			values.append_array([str(point.x),str(point.y),str(point.z)])
		for index in actor.claws.blades.size():
			var socket := actor.claws.strike_point(index,0.) if actor.claws.fraction>.006 else actor.claws.blades[index].global_position
			var tip := actor.claws.strike_point(index,1.)
			values.append_array([str(socket.x),str(socket.y),str(socket.z),str(tip.x),str(tip.y),str(tip.z)])
		for upper in upper_joints.size():
			var point := rig.get_bone_global_pose(upper_joints[upper])
			var center := rig.to_global(point*Vector3(0,.075,0) if upper<2 else point.origin)
			values.append_array([str(center.x),str(center.y),str(center.z)])
		var four_position: Variant = actor.graph.tree.get("parameters/FourContact/current_position")
		values.append(str(four_position if four_position!=null else -1.0))
		log_file.store_csv_line(values)
		if capture and tick%sample_stride==0:
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_jpg(out.path_join("frame-%05d.jpg" % shot),.92)
			shot += 1
		tick += 1

func gait() -> void:
	await frames(42,"idle")
	arena.control.stick = Vector2.UP*.60
	await frames(52,"walk_slow")
	arena.control.stick = Vector2.UP
	await frames(90,"walk")
	arena.control.touch_running = true
	await frames(38,"accelerate")
	await frames(78,"sprint")
	arena.control.touch_running = false
	await frames(43,"return_walk")
	arena.control.stick = Vector2.ZERO
	await frames(44,"stop")

func hands() -> void:
	await frames(25,"idle")
	arena.control.push(&"claws")
	await frames(42,"extend")
	await frames(35,"guard")
	arena.control.stick = Vector2.UP*.58
	await frames(50,"armed_walk")
	arena.control.stick = Vector2.ZERO
	await frames(16,"stop")
	arena.control.push(&"attack")
	await frames(40,"slash")
	arena.control.push(&"attack")
	await frames(46,"slash_follow")
	arena.control.push(&"claws")
	await frames(48,"retract")

func actions() -> void:
	arena.control.push(&"attack")
	await frames(32,"jab")
	arena.control.push(&"attack")
	await frames(32,"cross")
	arena.control.push(&"attack")
	await frames(58,"recovery")
	arena.control.stick = Vector2.UP
	arena.control.touch_running = true
	await frames(78,"run")
	arena.control.push(&"jump")
	await frames(84,"jump")
	arena.control.stick = Vector2.ZERO
	arena.control.touch_running = false
	await frames(30,"settle")
	arena.reset_player()
	arena.spawner.spawn(1,&"brawler",&"neutral")
	target = arena.spawner.enemies[-1]
	target.global_position = actor.global_position+Vector3(0,0,1.30)
	target.rotation.y = .0
	target.infinite = true
	arena.intelligence.enabled = false
	await frames(15,"reaction")
	target.receive_hit(8,Vector3(.55,.14,2.92),target.global_position+Vector3.UP*1.12,99990,&"Clavicle_L",&"fist",actor)
	await frames(92,"reaction")
	target.receive_hit(8,Vector3(.64,.10,-5.45),target.global_position+Vector3.UP*1.08,99991,&"Chest",&"fist",actor)
	await frames(220,"recovery")

func combo(sharp: bool) -> void:
	if sharp:
		arena.control.push(&"claws")
		await frames(37,"extend")
	var mode := "claws" if sharp else "fists"
	arena.control.push(&"attack")
	for i in 2:
		var prior := actor.combat.strike_id
		for j in 35:
			await frames(1,mode)
			if not actor.combat.active.is_empty() and actor.combat.strike_id!=prior and actor.combat.phase()>=.42:
				break
		arena.control.push(&"attack")
		await frames(2,mode)
	await frames(78,mode)

func stress() -> void:
	arena.control.push(&"jump")
	await frames(61,"flat_jump")
	arena.control.stick = Vector2.UP
	arena.control.touch_running = true
	await frames(22,"biped_run")
	arena.control.push(&"jump")
	await frames(65,"biped_jump")
	await frames(52,"sprint")
	arena.control.push(&"claws")
	await frames(64,"sprint_open")
	arena.control.stick = Vector2(1,-.38)
	await frames(38,"sprint_curve")
	arena.control.stick = Vector2.DOWN
	await frames(48,"reverse")
	arena.control.stick = Vector2.ZERO
	arena.control.touch_running = false
	await frames(34,"brake")

func feral() -> void:
	actor.position = Vector3(0,.035,-20)
	await frames(18,"idle")
	arena.control.stick = Vector2.UP
	arena.control.touch_running = true
	await frames(154,"charge")
	arena.control.push(&"jump")
	await frames(68,"jump_and_land")
	arena.control.touch_running = false
	arena.control.stick = Vector2.ZERO
	await frames(32,"brake")

func groups() -> void:
	arena.spawner.rivals(16)
	arena.camera.yaw = .25
	await frames(360,"rivals")

func profiles() -> void:
	for style in [&"training",&"brawler",&"brute",&"runner",&"gunner",&"guard",&"coward"]:
		arena.intelligence.enabled = false
		arena.reset_player()
		arena.spawner.clear()
		arena.spawner.spawn(1,style,&"hostile")
		target = arena.spawner.enemies[-1]
		target.position = actor.position+Vector3(.19,0,3.0)
		target.rotation.y = PI
		await frames(48,"npc_"+String(style)+"_idle")
		arena.intelligence.enabled = true
		await frames(115,"npc_"+String(style)+"_active")

func run() -> void:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--capture="):
			out = argument.trim_prefix("--capture=")
		if argument.begins_with("--angle="):
			camera_mode = argument.trim_prefix("--angle=")
		if argument.begins_with("--scenario="):
			scenario = argument.trim_prefix("--scenario=")
		if argument.begins_with("--sample-stride="):
			sample_stride = maxi(1,argument.trim_prefix("--sample-stride=").to_int())
		if argument=="--axes":
			show_axes = true
	capture = DisplayServer.get_name()!="headless"
	DirAccess.make_dir_recursive_absolute(out)
	arena = load("res://scenes/sandbox/sandbox.tscn").instantiate()
	root.add_child(arena)
	actor = arena.hero
	rig = actor.graph.skeleton
	for name in [&"Pelvis",&"Thigh_L",&"Shin_L",&"Foot_L",&"Thigh_R",&"Shin_R",&"Foot_R"]:
		joints.append(rig.find_bone(name))
	for name in [&"Hand_L",&"Hand_R",&"UpperArm_L",&"UpperArm_R"]:
		upper_joints.append(rig.find_bone(name))
	arena.hud.hide()
	arena.settings.effects = false
	arena.settings.impact_shake = .0
	arena.settings.sound = false
	arena.debug.draw_paths = show_axes
	camera = Camera3D.new()
	camera.fov = 49
	root.add_child(camera)
	if camera_mode!="game":
		camera.make_current()
		arena.camera.set_physics_process(false)
	log_file = FileAccess.open(out.path_join("motion.csv"),FileAccess.WRITE)
	var names := PackedStringArray(["segment","tick","action","phase","quad","speed","reveal"])
	for part in ["body","hips","thigh_l","shin_l","foot_l","thigh_r","shin_r","foot_r"]:
		for axis in ["x","y","z"]:
			names.append(part+"_"+axis)
	for index in 4:
		for part in ["socket","tip"]:
			for axis in ["x","y","z"]:
				names.append("%s%d_%s" % [part,index,axis])
	for part in ["palm_l","palm_r","shoulder_l","shoulder_r"]:
		for axis in ["x","y","z"]:
			names.append(part+"_"+axis)
	names.append("four_position")
	log_file.store_csv_line(names)
	await frames(24,"")
	match scenario:
		"hands": await hands()
		"actions": await actions()
		"combo":
			await combo(false)
			await frames(65,"settle")
			await combo(true)
		"stress": await stress()
		"feral": await feral()
		"groups": await groups()
		"profiles": await profiles()
		_: await gait()
	log_file.close()
	quit()
