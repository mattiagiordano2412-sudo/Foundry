extends SceneTree

const CHECKPOINTS := [
	["porto-downtown",0,Vector2(-1410,-710),1],
	["lido-citta",0,Vector2(-490,-681),-1],
	["lido-aerodromo",0,Vector2(314,-782),1],
	["aerodromo-bosco",5,Vector2(969,-385),1],
	["citta-collina",1,Vector2(-1308,495),-1],
	["valle-industria",7,Vector2(-324,615),1],
	["valle-borgo",4,Vector2(479,468),1],
	["borgo-marina",2,Vector2(1215,408),1],
	["marina-costa",6,Vector2(1215,1092),-1],
]

func _initialize() -> void:
	call_deferred(&"shoot")

func shoot() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or DisplayServer.get_name()=="headless":
		printerr("A display and an absolute output directory are required.")
		quit(1)
		return
	var output := args[-1]
	DirAccess.make_dir_recursive_absolute(output)
	root.size = Vector2i(1280,720)
	root.content_scale_size = Vector2i(1280,720)
	change_scene_to_file("res://scenes/island/unhinged.tscn")
	await scene_changed
	var arena := current_scene
	arena.hero.hide()
	arena.hud.hide()
	var view := Camera3D.new()
	view.far = 1400
	view.fov = 63
	arena.add_child(view)
	view.make_current()
	for shot in CHECKPOINTS:
		var route: PackedVector2Array = arena.island.road_segments[shot[1]]
		var center: Vector2 = shot[2]
		var best := 1
		var distance := INF
		for i in range(1,route.size()-1):
			var error := center.distance_squared_to(route[i])
			if error<distance:
				best = i
				distance = error
		var direction := route[best-1].direction_to(route[best+1])
		var point := route[best]+direction.orthogonal()*float(shot[3])*3.6
		var target := route[mini(best+8,route.size()-1)]
		var y: float = arena.island.road_height(point,12.2)
		view.position = Vector3(point.x,y+1.67,point.y)
		view.look_at(Vector3(target.x,arena.island.road_height(target,12.2)+2.35,target.y))
		for i in 2:
			await RenderingServer.frame_post_draw
		var filename := output.path_join(shot[0]+".png")
		if root.get_texture().get_image().save_png(filename)!=OK:
			printerr("Capture failed: ",filename)
			quit(1)
			return
		print("Captured ",filename)
	quit()
