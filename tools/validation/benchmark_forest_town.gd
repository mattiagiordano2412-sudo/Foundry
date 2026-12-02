extends SceneTree

var town: Node

func _initialize() -> void:
	call_deferred(&"run")

func frames(count: int) -> void:
	for i in count:
		await physics_frame

func run() -> void:
	var low := "--low-power" in OS.get_cmdline_user_args()
	change_scene_to_file("res://scenes/forest_town/forest_town.tscn")
	await scene_changed
	town = current_scene
	town.settings.sound = false
	town.settings.low_power = low
	town.apply_power_mode()
	town.apply_town_render_profile()
	town.hero.reset_at(Vector3(13.8,.035,-12.0))
	town.hero.health = 100.0
	town.camera.yaw = PI
	town.camera.pitch = -.24
	town.camera.global_position = town.hero.position+Vector3.UP*1.13
	town.intelligence.attacks_enabled = true
	await frames(18)
	town.waves.number = 3
	town.waves.active = true
	town.waves.rest = .10
	town.spawner.spawn(7,&"brawler",&"hostile")
	town.spawner.spawn(5,&"guard",&"guard")
	for enemy: SandboxDummy in town.spawner.enemies:
		enemy.low_power = low
	await frames(32)
	var samples: Array[float] = []
	var draw_calls: Array[int] = []
	var peak_count := 0
	var last := Time.get_ticks_usec()
	for i in 76:
		await process_frame
		var instant := Time.get_ticks_usec()
		samples.append((instant-last)/1000.0)
		last = instant
		draw_calls.append(int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
		peak_count = maxi(peak_count,town.spawner.enemies.size())
		if i%45==0:
			town.control.push(&"heavy")
		if i%111==0:
			town.control.push(&"claws")
	samples.sort()
	draw_calls.sort()
	var middle := samples.size()/2
	var p95 := floori(samples.size()*.95)
	print("TOWN BENCH cap=",Engine.max_fps," resolution=",root.size," scale=",root.scaling_3d_scale,
		" renderer=",RenderingServer.get_video_adapter_name()," peak_npc=",peak_count,
		" median_ms=",snappedf(samples[middle],.01)," p95_ms=",snappedf(samples[p95],.01),
		" median_draws=",draw_calls[middle]," p95_draws=",draw_calls[p95])
	quit(0 if peak_count>=10 else 1)
