extends SceneTree
var arena: Node
var hero: SandboxHero
var capture := ""
var index := 0

func _initialize():
	call_deferred("run")

func frames(count: int):
	for i in count:
		await physics_frame

func shot():
	RenderingServer.force_draw(false)
	RenderingServer.force_sync()
	var picture := root.get_texture().get_image()
	if picture!=null:
		if picture.get_size()!=Vector2i(640,360):
			picture.resize(640,360)
		picture.save_jpg("%s/%04d.jpg" % [capture,index],.87)
	index += 1

func scene_start():
	arena.reset_player()
	arena.spawner.clear()
	hero.position = Vector3(0,.035,-20)
	arena.camera.yaw = 1.14
	arena.camera.pitch = -.12
	arena.camera.distance = 3.40
	await frames(24)

func walk(run_now: bool, feral: bool):
	await scene_start()
	hero.tuning.auto_quad = feral
	# Project a world-space +Z demand into the side camera's input axes.
	var input := Vector3.BACK.rotated(Vector3.UP,-1.14)
	arena.control.stick = Vector2(-input.x,-input.z)
	arena.control.touch_running = run_now
	await frames(160 if feral else 45)
	var rig := hero.graph.skeleton
	var hand := rig.find_bone(&"Hand_R")
	var chest := rig.find_bone(&"Chest")
	var low_x := INF
	var high_x := -INF
	var lean := 0.0
	var loops := 0.0
	var p := hero.graph.gait_phase
	var moving := 0.0
	var no_palms := 0
	var palm_ticks := 0
	for i in 120:
		await frames(1)
		var q := hero.graph.gait_phase
		loops += fposmod(q-p,1.0)
		p = q
		var point := rig.get_bone_global_pose(hand).origin
		low_x = minf(low_x,point.x)
		high_x = maxf(high_x,point.x)
		lean = maxf(lean,absf(rig.get_bone_global_pose(chest).basis.y.normalized().x))
		moving += Vector2(hero.get_real_velocity().x,hero.get_real_velocity().z).length()/120.0
		palm_ticks += int(hero.hand_planted.has(true))
		no_palms += int(not hero.hand_planted.has(true))
		if not capture.is_empty() and i%3==0:
			shot()
	print("METRIC %s speed=%.2f cycles/s=%.2f hand_lateral_cm=%.1f chest_lateral=%.3f palms=%d/%d" % [
		"feral" if feral else ("run" if run_now else "walk"),moving,loops*.5,(high_x-low_x)*100.0,lean,palm_ticks,palm_ticks+no_palms])

func punch(moving: bool):
	await scene_start()
	arena.camera.yaw = 1.27
	arena.camera.distance = 3.5
	var profile: EnemyProfile = arena.intelligence.profiles[&"training"]
	arena.spawner.spawn_at(hero.global_position+Vector3(.06,0,.98),Vector3.FORWARD,profile,&"neutral")
	await frames(20)
	var initial: Vector3 = hero.position
	var enemy: SandboxDummy = arena.spawner.enemies[0]
	var input := Vector3.BACK.rotated(Vector3.UP,-1.27)
	if moving:
		arena.control.stick = Vector2(-input.x,-input.z)
	arena.control.push(&"attack" if moving else &"heavy")
	for i in 70:
		await frames(1)
		if i==18 and moving:
			arena.control.stick = Vector2(input.x,input.z)
			arena.control.push(&"attack")
		if i==39:
			arena.control.stick = Vector2.ZERO
		if not capture.is_empty() and i%3==0:
			shot()
	print("METRIC attack input=",moving," damage=",100.0-enemy.health," player displacement=",hero.position-initial)

func run():
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture="):
			capture = arg.trim_prefix("--capture=")
			DirAccess.make_dir_recursive_absolute(capture)
	arena = load("res://scenes/sandbox/sandbox.tscn").instantiate()
	root.add_child(arena)
	hero = arena.hero
	arena.settings.sound = false
	arena.hud.hide()
	for child in arena.stage.get_children():
		if child is Light3D:
			child.shadow_enabled = false
	await walk(false,false)
	await walk(true,false)
	await walk(true,true)
	await punch(true)
	await punch(false)
	quit()
