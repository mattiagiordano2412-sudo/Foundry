extends SceneTree

const Fleet := preload("res://scripts/vehicles/fleet_catalog.gd")
const Models := preload("res://assets/vehicles/geometry.gd")
var destination := "/tmp/vehicle-studio"
var masks := false
var windshields := false
var noses := false
var all_angles := false
var orbit := false
var match_reference := false
var geometry := {}
var only := PackedStringArray()

func _initialize() -> void:
	call_deferred(&"shoot")

func shoot() -> void:
	for argument in OS.get_cmdline_user_args():
		if argument=="--masks":
			masks = true
		if argument=="--windshields":
			windshields = true
		if argument=="--noses":
			noses = true
		if argument=="--all-angles":
			all_angles = true
		if argument=="--orbit":
			orbit = true
		if argument=="--match-reference":
			match_reference = true
		if argument.begins_with("--only="):
			only = argument.trim_prefix("--only=").split(",")
		if argument.begins_with("--output="):
			destination = argument.trim_prefix("--output=")
	DirAccess.make_dir_recursive_absolute(destination)
	var studio := Node3D.new()
	root.add_child(studio)
	root.size = Vector2i(464,314) if orbit and not all_angles else Vector2i(584,396)
	var landmarks := {}
	if match_reference:
		root.size = Vector2i(820,724)
		landmarks = JSON.parse_string(FileAccess.get_file_as_string("res://tools/validation/reference_front_landmarks.json"))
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
		lamp.shadow_enabled = angles.y<0 and not orbit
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
		if (windshields or noses or all_angles or orbit or match_reference) and rider:
			studio.remove_child(car)
			car.free()
			continue
		var focus := Vector3(0,size[1]*.53,0)
		var headroom := 1.26 if id in ["short_4x4","city_compact","delivery_van","work_van"] else 1.15
		if rider:
			headroom = 1.18
		var full_size := maxf(size[2]*.69,size[1]*1.12)*headroom
		var views: Array = ["front","side","rear"] if rider else ["front","rear"]
		var glass_focus := focus
		if match_reference:
			views = ["reference"]
		elif noses:
			views = ["nose-quarter","nose-head"]
		elif all_angles:
			views = ["front","head","front-right","left","right","rear","rear-right","back","top","bottom","steer-left","steer-right"]
		elif orbit:
			views = []
		elif windshields:
			var pane := windshield_axis(car)
			if not pane.has("focus"):
				push_error("Missing front glazing for "+id)
				quit(1)
				return
			glass_focus = pane.focus
			geometry[id] = pane
			views = ["front","profile","glass-quarter","glass-head","glass-profile"]
		var angles := {"front":Vector3(5,1.62,7),"side":Vector3(8,.20,0),"rear":Vector3(-5,1.78,-7),
			"reference":Vector3(5,1.62,7),
			"head":Vector3(0,.70,8),"front-right":Vector3(-5,1.62,7),
			"left":Vector3(8,.11,0),"right":Vector3(-8,.11,0),"rear-right":Vector3(5,1.78,-7),
			"back":Vector3(0,.72,-8),"top":Vector3(0,8,-.01),"bottom":Vector3(0,-8,-.01),
			"steer-left":Vector3(5,.25,7),"steer-right":Vector3(-5,.25,7),
			"profile":Vector3(8,0,0),"glass-quarter":Vector3(5,1.62,7),
			"glass-head":Vector3(0,.35,8),"glass-profile":Vector3(8,0,0),
			"nose-quarter":Vector3(5,1.30,9),"nose-head":Vector3(0,.49,9)}
		if orbit:
			for shot in range(24):
				var phase := TAU*shot/24
				var label := "orbit-%02d"%shot
				views.append(label)
				angles[label] = Vector3(sin(phase+.56)*8.0,1.25+.75*cos(phase),cos(phase+.56)*8.0)
		for view in views:
			var is_detail: bool = view.begins_with("glass-")
			var look := glass_focus if is_detail else focus
			var angle: Vector3 = angles[view]
			camera.size = size[0]*.78 if is_detail else full_size
			if view in ["top","bottom"]:
				camera.size = size[2]*1.18
			if noses:
				look = Vector3(0,minf(size[1]*.51,1.05)*.81,size[2]*.475)
				camera.size = size[0]*.91
			camera.position = look+angle
			camera.look_at(look,Vector3.BACK if view in ["top","bottom"] else Vector3.UP)
			if match_reference:
				fit_to_reference(camera,car,id,landmarks[id],size[0])
			floor_model.visible = view!="bottom"
			if view.begins_with("steer-"):
				var sign_turn := 1.0 if view=="steer-left" else -1.0
				var left := car.find_child(id+"_WheelFL",true,false) as Node3D
				var right := car.find_child(id+"_WheelFR",true,false) as Node3D
				var turn := deg_to_rad(Fleet.ENTRIES[i][5][4])*sign_turn
				left.rotation.y = turn
				right.rotation.y = turn
				left.position.y += .035*sign_turn
				right.position.y -= .035*sign_turn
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
			if view.begins_with("steer-"):
				var left := car.find_child(id+"_WheelFL",true,false) as Node3D
				var right := car.find_child(id+"_WheelFR",true,false) as Node3D
				var sign_turn := 1.0 if view=="steer-left" else -1.0
				left.rotation.y = 0
				right.rotation.y = 0
				left.position.y -= .035*sign_turn
				right.position.y += .035*sign_turn
		studio.remove_child(car)
		car.free()
	if windshields:
		var file := FileAccess.open(destination.path_join("glass.json"),FileAccess.WRITE)
		if not file:
			quit(1)
			return
		file.store_string(JSON.stringify(geometry,"  "))
	quit()

func fit_to_reference(camera: Camera3D,car: Node3D,id: String,points: Dictionary,width: float) -> void:
	var track: Dictionary = Models.SIZES[id]
	var horizontal_span: float = points.rear_wheel_x-points.front_wheel_x
	var projected_along: float = horizontal_span/track.wheelbase
	var scale := maxf(points.front_tire_height/(2.0*track.radius),projected_along/.80)
	var yaw := asin(projected_along/scale)
	var rise: float = points.front_wheel_y-points.rear_wheel_y
	var pitch := asin(clampf(rise/(scale*track.wheelbase*cos(yaw)),0,.45))
	var front_wheel := car.find_child(id+"_WheelFR",true,false) as Node3D
	var hub := Vector3(width*.5+.032-float(track.get("front_wheel_inset",0)),
		front_wheel.position.y,front_wheel.position.z)
	camera.size = root.size.y/(scale*2.0)
	camera.position = hub+Vector3(sin(yaw)*cos(pitch),sin(pitch),cos(yaw)*cos(pitch))*10
	camera.look_at(hub)
	var target := Vector2(points.front_wheel_x+50.0,points.front_wheel_y)*2.0
	var adjustment := (Vector2(root.size)*.5-target)/(scale*2.0)
	camera.position += camera.basis.x*adjustment.x-camera.basis.y*adjustment.y

func windshield_axis(car: Node3D) -> Dictionary:
	var bottom := Vector3(0,INF,0)
	var top := Vector3(0,-INF,0)
	for part: MeshInstance3D in car.find_children("*","MeshInstance3D",true,false):
		for index in part.mesh.get_surface_count():
			var material := part.get_active_material(index)
			if not material:
				continue
			var material_name := material.resource_name.to_lower()
			if not material_name.begins_with("windscreen ") and material_name!="tinted laminated windscreen":
				continue
			var vertices: PackedVector3Array = part.mesh.surface_get_arrays(index)[Mesh.ARRAY_VERTEX]
			for vertex in vertices:
				var p := part.to_global(vertex)
				if absf(p.x)>.008:
					continue
				if p.y<bottom.y:
					bottom = p
				if p.y>top.y:
					top = p
	if not bottom.is_finite() or not top.is_finite():
		return {}
	var displacement := top-bottom
	return {"focus":(top+bottom)*.5,"rake":rad_to_deg(atan2(-displacement.z,displacement.y)),
		"height":displacement.y,"run":-displacement.z}
