extends SceneTree

const SHOTS := [
	["01-downtown-aerea",Vector3(-1400,850,293),Vector3(-1083,0,-353),51.0],
	["02-marina-aerea",Vector3(1669,635,1403),Vector3(1160,0,792),50.0],
	["03-viale-finanziario",Vector3(-1242,3.2,-371),Vector3(-1105,5.4,-375),62.0],
	["04-piazza",Vector3(-1200,3.24,-324),Vector3(-1157,8,-341),56.0],
	["05-mercato-del-porto",Vector3(-1433,3.2,-240),Vector3(-1396,4.2,-267),67.0],
	["06-stazione",Vector3(-1244,3.1,-124),Vector3(-1213,5.50,-144),58.0],
	["07-viale-delle-palme",Vector3(1109,3.24,782),Vector3(1190,6.6,808),63.0],
	["08-passeggiata-marina",Vector3(1246,3.18,1069),Vector3(1177,5.5,1026),63.0],
	["09-borgo-collinare",Vector3(-1199,19.5,575),Vector3(-1270,53,667),56.0],
	["10-valle-stazione",Vector3(-369,3.18,737),Vector3(-317,8.0,707),62.0],
	["11-lido",Vector3(-249,2.7,-913),Vector3(-232,-.6,-971),66.0],
]
const ROUTE_SHOTS := [
	["13-riva-commerciale",Vector2(1201,806),Vector2(1291,795),61.0],
	["14-mercato-e-vetrine",Vector2(-1446,-231),Vector2(-1470,-314),58.0],
	["15-fondovalle",Vector2(451,540),Vector2(491,514),62.0],
	["16-lungomare-a-piedi",Vector2(1241,1133),Vector2(1205,1090),61.0],
	["17-piazzale-stazione",Vector2(-1210,-122),Vector2(-1218,-145),60.0],
	["18-base-della-scalinata",Vector2(-239,-934),Vector2(-229,-1001),64.0],
	["19-ultimo-isolato",Vector2(-1610,-197),Vector2(-1580,-106),60.0],
	["20-strada-collinare",Vector2(-1292,471),Vector2(-1242,531),61.0],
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
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var view := Camera3D.new()
	view.far = 2500
	arena.add_child(view)
	view.make_current()
	for shot in SHOTS:
		view.position = shot[1]
		if view.position.y<100:
			view.position.y = arena.island.road_height(Vector2(view.position.x,view.position.z),10)+1.73
		view.look_at(shot[2])
		view.fov = shot[3]
		await draw(output,shot[0])
	for shot in ROUTE_SHOTS:
		var point: Vector2 = shot[1]
		var aim: Vector2 = shot[2]
		view.position = Vector3(point.x,arena.island.road_height(point,10)+1.78,point.y)
		view.look_at(Vector3(aim.x,arena.island.road_height(aim,10)+2.35,aim.y))
		view.fov = shot[3]
		await draw(output,shot[0])
	if "service_rooms" in arena.island and not arena.island.service_rooms.is_empty():
		for i in [0,arena.island.service_rooms.size()-1]:
			var store: Dictionary = arena.island.service_rooms[i]
			var origin: Vector3 = store.entrance
			var target: Vector3 = store.interior
			view.position = origin+(origin-target).normalized()*3.4+Vector3.UP*1.72
			view.look_at(target+Vector3.UP*1.4)
			view.fov = 62
			await draw(output,"negozio-%02d"%i)
	view.far = 9200
	view.projection = Camera3D.PROJECTION_ORTHOGONAL
	view.position = Vector3(0,3200,3600)
	view.look_at(Vector3.ZERO)
	view.size = 2710
	for node in arena.island.get_children():
		if node is WorldEnvironment:
			node.environment.fog_enabled = false
	await draw(output,"12-panorama")
	view.position = Vector3(-120,2750,4300)
	view.look_at(Vector3(0,20,-42))
	view.size = 2310
	await draw(output,"21-isola-obliqua")
	quit()

func draw(output: String, name_value: String) -> void:
	for i in 2:
		await RenderingServer.frame_post_draw
	var filename := output.path_join(name_value+".png")
	if root.get_texture().get_image().save_png(filename)!=OK:
		printerr("Capture failed: ",filename)
		quit(1)
	print(filename)
