extends SceneTree

func _initialize() -> void:
	call_deferred(&"run")

func run() -> void:
	root.size = Vector2i(1280,720)
	root.content_scale_size = Vector2i(1280,720)
	var start := Time.get_ticks_msec()
	change_scene_to_file("res://scenes/island/unhinged.tscn")
	await scene_changed
	var scene := current_scene
	print("Scene ready in ",Time.get_ticks_msec()-start," ms; static memory ",Performance.get_monitor(Performance.MEMORY_STATIC)/1048576.0," MiB")
	Engine.max_fps = 0
	var old := "--island-legacy" in OS.get_cmdline_user_args()
	var checkpoints := [Vector3(-106,1.8,-35),Vector3(-175,1.8,-119),Vector3(78,1.8,8)] if old else [
		Vector3(-1105,3.2,-371),Vector3(-1654,3.1,-919),Vector3(1185,7.2,-363),Vector3(1246,3.2,983)]
	var targets := [Vector3(-81,3,-50),Vector3(-183,4,-89),Vector3(100,2.7,-19)] if old else [
		Vector3(-1144,9,-385),Vector3(-1662,5.75,-889),Vector3(1220,8,-544),Vector3(1247,14,850)]
	var camera := Camera3D.new()
	camera.far = scene.camera.camera.far
	scene.stage.add_child(camera)
	camera.make_current()
	for i in checkpoints.size():
		camera.position = checkpoints[i]
		camera.look_at(targets[i])
		for j in 6:
			await RenderingServer.frame_post_draw
		var samples: Array[float] = []
		var draws: Array[int] = []
		var last := Time.get_ticks_usec()
		for j in 25:
			await RenderingServer.frame_post_draw
			var new := Time.get_ticks_usec()
			samples.append((new-last)/1000.0)
			last = new
			draws.append(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
		samples.sort()
		draws.sort()
		print("VISTA ",i," p50=",samples[12]," ms p95=",samples[23]," ms draws=",draws[12])
	quit()
