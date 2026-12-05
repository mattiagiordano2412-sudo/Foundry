extends SceneTree
## Capture the actual wearable meshes, in order of stable identity.

const Catalog := preload("res://scripts/civilians/catalog.gd")
const Appearance := preload("res://scripts/civilians/appearance.gd")

func _initialize() -> void:
	render.call_deferred()

func render() -> void:
	var output := OS.get_cmdline_user_args()[-1]
	DirAccess.make_dir_recursive_absolute(output)
	root.size = Vector2i(1280,320)
	root.content_scale_size = Vector2i(1280,320)
	var studio := Node3D.new()
	root.add_child(studio)
	var world := WorldEnvironment.new()
	var ambience := Environment.new()
	ambience.background_mode = Environment.BG_COLOR
	ambience.background_color = Color("#9ca9a8")
	ambience.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	ambience.ambient_light_color = Color("#e6ebe7")
	ambience.ambient_light_energy = .48
	world.environment = ambience
	studio.add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42,-33,0)
	sun.light_energy = .70
	sun.shadow_enabled = true
	studio.add_child(sun)
	var floor_mesh := PlaneMesh.new()
	floor_mesh.size = Vector2(26,35)
	var floor_surface := MeshInstance3D.new()
	floor_surface.mesh = floor_mesh
	var floor_finish := StandardMaterial3D.new()
	floor_finish.albedo_color = Color("#a6b6ad")
	floor_finish.roughness = .91
	floor_surface.material_override = floor_finish
	studio.add_child(floor_surface)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 2.71
	studio.add_child(camera)
	camera.position = Vector3(0,2.25,8)
	camera.look_at(Vector3(0,.94,0))
	camera.make_current()
	for i in Catalog.ZONES.size():
		var neighbors := Catalog.people_at(i)
		for offset in range(0,neighbors.size(),8):
			var lineup := Node3D.new()
			studio.add_child(lineup)
			var row := neighbors.slice(offset,offset+8)
			for j in row.size():
				var person := Appearance.new()
				person.fit(row[j])
				person.position.x = (float(j)-3.5)*1.31
				person.rotation.y = (-.27+.11*(j%4))
				lineup.add_child(person)
				person.pose(.08,0.0,0,0.0,0.0)
			await process_frame
			await RenderingServer.frame_post_draw
			var art := root.get_texture().get_image()
			if art.save_png(output.path_join("zone-%02d-%d.png"%[i,offset/8]))!=OK:
				quit(1)
				return
			lineup.free()
	print("Rendered all ",Catalog.ZONES.size()*Catalog.PEOPLE_PER_ZONE," in-game designs")
	quit()
