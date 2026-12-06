extends SceneTree
# Fixed positions and game hours. Prologue retains the authored morning.
const WORLD := "res://scenes/island/unhinged.tscn"
const PROLOGUE := "res://scenes/prologue/prologue.tscn"
const FRAMES := [
	["lido-lungo-alto","aerial",Vector3(-414,103,-1133),Vector3(-118,17,-872),61.0],
	["lido-ovest-cammino","foot",Vector3(-402,3.7,-903),Vector3(-347,6.2,-881),62.0],
	["lido-est-cammino","foot",Vector3(10,3.82,-897),Vector3(66,6.12,-882),61.0],
	["lido-viale-auto","car",Vector3(-235,1.56,-879.7),Vector3(-160,1.56,-875),64.0],
	["porto-arrivo-alto","aerial",Vector3(-1743,61,-828),Vector3(-1629,8,-914),58.0],
	["valle-arrivo-alto","aerial",Vector3(235,50,336),Vector3(190,5,402),58.0],
	["valle-arrivo-auto","car",Vector3(170.5,1.56,363),Vector3(170.7,1.56,412),62.0],
	["golfo-ovest-alto","aerial",Vector3(1246,95,1425),Vector3(1090,12,1209),58.0],
	["golfo-ovest-piede","foot",Vector3(1050,3.52,1252),Vector3(1105,5.5,1215),63.0],
	["golfo-arrivo-auto","car",Vector3(1010,1.56,1151),Vector3(1048,1.56,1152),62.0],
	["fronte-ovest","foot",Vector3(1203,4.0,1150),Vector3(1151,4.35,1168),62.0],
	["passaggio-ovest","foot",Vector3(1258,4.0,1190),Vector3(1219,5.1,1207),59.0],
	["marina-nodo82","foot",Vector3(1381,3.55,1114),Vector3(1398,6.1,1089),65.0],
	["marina-piazze82","aerial",Vector3(1443,38,1163),Vector3(1376,7,1045),61.0],
	["marina-ponent84","aerial",Vector3(1125,45,1230),Vector3(1064,9,1086),62.0],
	["marina-acqua85","aerial",Vector3(1566,13.,1143),Vector3(1485,.1,1107),58.0],
	["01-isola","aerial",Vector3(-1990,1900,3350),Vector3(-150,0,-80),49.0],
	["02-baia","aerial",Vector3(1840,172,1400),Vector3(1264,18,1069),55.0],
	["02a-riva","aerial",Vector3(1547,83,1202),Vector3(1408,17,1052),57.0],
	["riva-ovest","aerial",Vector3(1398,43,1214),Vector3(1303,8.0,1124),57.0],
	["piazza-ovest","foot",Vector3(1302.5,3.10,1143.8),Vector3(1318,4.25,1126),65.0],
	["portici-ovest","foot",Vector3(1339,3.10,1140),Vector3(1362,5.1,1127),65.0],
	["03-marina","foot",Vector3(1256,5.0,1108),Vector3(1210,3.90,1096),58.0],
	["04-downtown","foot",Vector3(-1202,3.27,-322),Vector3(-1166,5.0,-333),65.0],
	["civico-alto85","aerial",Vector3(-1356,76,-490),Vector3(-1144,9,-322),60.0],
	["civic-lights89","foot",Vector3(-1199,3.3,-333.2),Vector3(-1178,3.5,-326.),64.0],
	["civic-front-lit89","foot",Vector3(-1191.8,3.38,-325.0),Vector3(-1201.5,2.50,-330.9),58.0],
	["05-mercato","foot",Vector3(-1213,3.24,-256),Vector3(-1178,4.7,-260),65.0],
	["06-colline","foot",Vector3(-1270,26.8,496),Vector3(-1296,26.0,502),64.0],
	["07-porto","foot",Vector3(-1654.7,3.38,-918.5),Vector3(-1669.3,6.4,-890.5),62.0],
	["08-lido","foot",Vector3(-229.6,4.0,-925.5),Vector3(-242.,1.4,-968),63.0],
	["09-hood","foot",Vector3(104.45,3.98,126.50),Vector3(97.28,3.53,123.45),64.0],
	["10-pine","foot",Vector3(178.15,3.83,186.45),Vector3(187.2,3.38,179.7),67.0],
	["11-deposito","foot",Vector3(-450,3.24,606),Vector3(-450,3.1,578),65.0],
	["12-valle","foot",Vector3(184.0,3.8,374.0),Vector3(191.,3.8,410.),67.0],
	["13-aerodromo","foot",Vector3(643,40.5,-548),Vector3(690,42,-569),64.0],
	["14-foresta","foot",Vector3(1119,5.4,-285),Vector3(1167,10.2,-314),58.0],
	["15-piccola-citta","foot",Vector3(744,3.55,256),Vector3(762,3.15,222),67.0],
	["16-foce","foot",Vector3(-222,3.6,1187),Vector3(-189,2.85,1224),64.0],
	["17-downtown-auto","car",Vector3(-1104,1.56,-378.6),Vector3(-1133,1.56,-375),62.0],
	["18-raccordo-auto","car",Vector3(170,1.49,314),Vector3(170,1.49,338),62.0],
	["19-marina-auto","car",Vector3(1440,1.53,500),Vector3(1411,1.53,611),62.0],
]
const INTRO := [
	["20-prologo","ground",Vector3(1003,1.72,-333),Vector3(998.5,1.40,-347),63.0],
	["21-ferrovia","foot",Vector3(1020,3.3,-241),Vector3(1042,3.15,-260),65.0],
]
const PHASES := [["night",21.25]]
var folder := ""
var selected := PackedStringArray()
var camera: Camera3D
var done := 0

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or DisplayServer.get_name()=="headless":
		quit(1)
		return
	folder = args[0]
	selected = OS.get_environment("FOUNDRY_ART_SHOTS").split(",",false)
	DirAccess.make_dir_recursive_absolute(folder)
	root.size = Vector2i(760,428)
	root.content_scale_size = Vector2i(760,428)
	RenderingServer.render_loop_enabled = false
	if await open_scene(WORLD):
		write_inventory(current_scene)
		for shot in FRAMES:
			if selected.is_empty() or shot[0] in selected:
				await photograph(current_scene,shot,PHASES)
	if "--skip-prologue" not in args and await open_scene(PROLOGUE):
		for shot in INTRO:
			if selected.is_empty() or shot[0] in selected:
				await photograph(current_scene,shot,[["morning",8.5]])
	print("WORLD_ART_FRAMES ",done)
	RenderingServer.render_loop_enabled = true
	quit(0 if done>0 else 1)

func open_scene(path: String) -> bool:
	if change_scene_to_file(path)!=OK:
		printerr("Cannot open ",path)
		return false
	await scene_changed
	var scene := current_scene
	if not scene or not scene.get("island"):
		return false
	scene.hud.hide()
	scene.hero.hide()
	scene.settings.sound = false
	if scene.get("weather"):
		scene.weather.set_process(false)
	if scene.get("civilians"):
		scene.civilians.clock_rate = 0.0
	if path==PROLOGUE:
		scene.set_process(false)
		scene.set_physics_process(false)
	camera = Camera3D.new()
	camera.far = 6000.0
	camera.cull_mask = scene.camera.camera.cull_mask
	scene.stage.add_child(camera)
	return true

func write_inventory(scene: Node) -> void:
	var island: Node = scene.island
	var counts := {}
	var pins := []
	for marker in island.REGION_PINS:
		pins.append({"zone":marker[1],"x":marker[0].x,"z":marker[0].y})
	for item in island.inventory:
		counts[String(item.kind)] = int(counts.get(String(item.kind),0))+1
	var output := FileAccess.open(folder.path_join("inventory.json"),FileAccess.WRITE)
	output.store_string(JSON.stringify({"pins":pins,"review_zones":FRAMES.map(func(shot: Array) -> String: return shot[0]),
		"prologue_zones":INTRO.map(func(shot: Array) -> String: return shot[0]),"plot_records":counts,
		"road_sections":island.road_segments.size(),"foot_sections":island.walking_routes.size(),
		"civilian_districts":scene.civilians.wards.map(func(ward: Dictionary) -> int: return ward.key) if scene.get("civilians") else []},"  "))

func photograph(scene: Node,shot: Array,hours: Array) -> void:
	var eye: Vector3 = shot[2]
	var aim: Vector3 = shot[3]
	var car: Node3D
	if shot[1]=="ground":
		eye.y += scene.island.ground(Vector2(eye.x,eye.z))
		aim.y += scene.island.ground(Vector2(aim.x,aim.z))
	if shot[1]=="car":
		car = scene.fleet.cars[0]
		var direction := (aim-eye).normalized()
		var heading := atan2(direction.x,direction.z)
		car.park_at(eye,heading)
		scene.fleet.enter(car)
		scene.camera.reset_shot(eye+Vector3.UP*1.14,heading,-.12)
		scene.camera.camera.far = 1900.0
		scene.camera.camera.make_current()
	else:
		scene.hero.reset_at(scene.island.at(Vector2(eye.x,eye.z))+Vector3.UP*.15)
		camera.position = eye
		camera.look_at(aim)
		camera.fov = shot[4]
		camera.make_current()
	for sample in hours:
		scene.day_night.set_hour(sample[1])
		# Allow the real population to stream after changing intersection
		# or camera; don't draw an empty uninitialized plaza.
		for frame in 110:
			await physics_frame
		if scene.get("civilians"):
			var local:=0
			for ped in scene.civilians.active.values():
				if ped.global_position.distance_to(eye)<42. and camera.is_position_in_frustum(ped.global_position+Vector3.UP*.8):
					local+=1
			print("VISIBLE_PED ",shot[0]," ",sample[0]," ",local)
		for i in 3:
			if scene.get("day_night"):
				scene.day_night.set_hour(sample[1])
			await process_frame
		print("RENDERING ",shot[0]," ",sample[0])
		RenderingServer.force_draw(true,0.)
		var reflector:Node=scene.stage.get_node_or_null("MarinaPlanarReflection")
		if is_instance_valid(reflector) and reflector.wanted:
			# Wait for the mirrored render before reading the current frame.
			reflector.render_from(root.get_camera_3d())
			RenderingServer.force_draw(true,0.)
			var mirror_frame:Image=reflector.target.get_texture().get_image()
			if mirror_frame and not mirror_frame.is_empty():
				mirror_frame.save_png(folder.path_join("mirror-"+shot[0]+"-"+sample[0]+".png"))
				print("REFLECT_TEXTURE ",shot[0]," ",sample[0]," ",mirror_frame.get_size())
		var frame := root.get_texture().get_image()
		if "--render-counts" in OS.get_cmdline_user_args():
			var view := root.get_viewport_rid()
			var type := RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE
			print("VISIBLE ",shot[0]," ",sample[0]," calls=",RenderingServer.viewport_get_render_info(
				view,type,RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME),
				" primitives=",RenderingServer.viewport_get_render_info(view,type,RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME))
		RenderingServer.render_loop_enabled = false
		var filename: String = shot[0]+"-"+sample[0]+".png"
		if frame.save_png(folder.path_join(filename))==OK:
			done += 1
		print("ART_SHOT ",filename," ",eye," ",aim," ",sample[1]," ",shot[1])
	if car:
		scene.fleet.leave_to(scene.home)
		scene.hero.hide()
