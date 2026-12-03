extends SceneTree

const Fleet := preload("res://scripts/vehicles/fleet_catalog.gd")
const Models := preload("res://assets/vehicles/geometry.gd")
var destination := "/tmp/vehicle-studio"
var masks := false
var only := PackedStringArray()

func _initialize() -> void:
	call_deferred(&"shoot")

func shoot() -> void:
	for argument in OS.get_cmdline_user_args():
		if argument=="--masks":
			masks = true
		if argument.begins_with("--only="):
			only = argument.trim_prefix("--only=").split(",")
		if argument.begins_with("--output="):
			destination = argument.trim_prefix("--output=")
	DirAccess.make_dir_recursive_absolute(destination)
	var studio := Node3D.new()
	root.add_child(studio)
	root.size = Vector2i(584,396)
	var atmosphere := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("#b7c8d8")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#e3edf5")
	environment.ambient_light_energy = .58
	atmosphere.environment = environment
	studio.add_child(atmosphere)
	for angles in [Vector3(-49,-35,0),Vector3(-27,128,0)]:
		var lamp := DirectionalLight3D.new()
		lamp.rotation_degrees = angles
		lamp.light_energy = .78 if angles.y<0 else .18
		lamp.shadow_enabled = angles.y<0
		studio.add_child(lamp)
	var floor_model := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(30,30)
	floor_model.mesh = plane
	var ground := StandardMaterial3D.new()
	ground.albedo_color = Color("#8292a3")
	ground.roughness = 1.0
	floor_model.material_override = ground
	studio.add_child(floor_model)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	studio.add_child(camera)
	camera.make_current()
	for i in Fleet.ENTRIES.size():
		var id: String = Fleet.ENTRIES[i][0]
		if not only.is_empty() and not only.has(id):
			continue
		var car: Node3D = load("res://assets/vehicles/"+id+".glb").instantiate()
		studio.add_child(car)
		var rider := car.find_child("scrambler_Rider",true,false) as Node3D
		if rider:
			rider.hide()
		var size: Array = Models.SIZES[id].size
		var focus := Vector3(0,size[1]*.53,0)
		var headroom := 1.26 if id in ["short_4x4","city_compact","delivery_van","work_van"] else 1.15
		if rider:
			headroom = 1.18
		camera.size = maxf(size[2]*.69,size[1]*1.12)*headroom
		for view in ["front","side","rear"] if rider else ["front","rear"]:
			var angle: Vector3 = {"front":Vector3(5,1.62,7),"side":Vector3(8,.20,0),"rear":Vector3(-5,1.78,-7)}[view]
			camera.position = focus + angle
			camera.look_at(focus)
			await process_frame
			RenderingServer.force_draw(false)
			var image := root.get_texture().get_image()
			if image.save_png(destination.path_join("%02d-%s.png"%[i+1,view]))!=OK:
				quit(1)
				return
			if masks and view!="rear":
				var normal_colour := environment.background_color
				environment.background_color = Color("#ff00dd")
				floor_model.hide()
				RenderingServer.force_draw(false)
				var mask_image := root.get_texture().get_image()
				if mask_image.save_png(destination.path_join("%02d-%s-mask.png"%[i+1,view]))!=OK:
					quit(1)
					return
				floor_model.show()
				environment.background_color = normal_colour
		studio.remove_child(car)
		car.free()
	quit()
