extends SceneTree

var output := ""
var notes := PackedStringArray(["scene,vehicle,x,y,z,yaw"])
var failures := 0

func _initialize() -> void:
	call_deferred(&"run")

func capture(view: Camera3D,name_value: String,where: Vector3,towards: Vector3,fov := 53.0) -> void:
	view.global_position = where
	view.look_at(towards)
	view.fov = fov
	view.make_current()
	RenderingServer.render_loop_enabled = true
	await RenderingServer.frame_post_draw
	RenderingServer.render_loop_enabled = false
	var shot := root.get_texture().get_image()
	if shot.save_png(output.path_join(name_value+".png"))!=OK:
		failures += 1
	print("Rendered matched view ",name_value)

func log_placement(zone: String, fleet: Node) -> void:
	for car: SandboxVehicle in fleet.cars:
		var p := car.spawn_pose.origin
		notes.append("%s,%s,%.5f,%.5f,%.5f,%.5f" % [zone,car.vehicle_id,p.x,p.y,p.z,car.spawn_pose.basis.get_euler().y])

func visit(scene_path: String) -> Node:
	change_scene_to_file(scene_path)
	await scene_changed
	var scene := current_scene
	scene.settings.sound = false
	scene.hud.hide()
	scene.hero.hide()
	for i in 3:
		await physics_frame
	return scene

func car_view(view: Camera3D, fleet: Node, identifier: String, label: String, fixed_offset := Vector3.ZERO) -> void:
	for car: SandboxVehicle in fleet.cars:
		if car.vehicle_id!=identifier:
			continue
		var point := car.spawn_pose.origin
		var axes := Basis(Vector3.UP,car.spawn_pose.basis.get_euler().y)
		var offset := axes*Vector3(3.5,1.72,4.0) if fixed_offset.is_zero_approx() else fixed_offset
		await capture(view,label,point+offset,point+Vector3.UP*.66,47.0)
		return
	failures += 1

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or args[0].begins_with("--"):
		quit(2)
		return
	output = args[0]
	DirAccess.make_dir_recursive_absolute(output)
	root.size = Vector2i(1050,590)
	root.content_scale_size = Vector2i(1050,590)
	RenderingServer.render_loop_enabled = false
	var region := await visit("res://scenes/island/unhinged.tscn")
	var city_view := Camera3D.new()
	region.add_child(city_view)
	var p: Vector3 = region.island.at(Vector2(-1403,-260))+Vector3.UP*.14
	var market := Transform3D(Basis(Vector3.UP,-.29),p)
	await capture(city_view,"01-mercato-ingresso",market*Vector3(0.0,2.10,12.25),market*Vector3(-1.7,2.58,-.8),68.0)
	await capture(city_view,"02-mercato-corsia",market*Vector3(1.25,1.64,8.2),market*Vector3(-2.2,1.25,-6.8),68.0)
	log_placement("metropoli",region.fleet)
	await car_view(city_view,region.fleet,"taxi","03-metropoli-taxi")
	await capture(city_view,"07-balconi",Vector3(1094.627,18.36,708.2358),Vector3(1083.842,15.66,682.8981),45.0)
	var towns := await visit("res://scenes/hood/pine_creek_hood.tscn")
	var town_view := Camera3D.new()
	towns.add_child(town_view)
	log_placement("pine-creek-hood",towns.fleet)
	await capture(town_view,"06-pine-fuel",Vector3(7.5,2.5,-11.2),Vector3(14.8,.72,-20.5),61.0)
	await car_view(town_view,towns.fleet,"work_pickup","04-pine-creek-pickup",Vector3(-4.3,1.72,2.4))
	await car_view(town_view,towns.fleet,"sport_coupe","05-hood-coupe")
	var file := FileAccess.open(output.path_join("placements.csv"),FileAccess.WRITE)
	if file==null:
		quit(2)
		return
	file.store_string("\n".join(notes)+"\n")
	file.close()
	quit(0 if failures==0 else 1)
