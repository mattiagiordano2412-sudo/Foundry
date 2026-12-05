extends SceneTree
const Catalog := preload("res://scripts/civilians/catalog.gd")
const Appearance := preload("res://scripts/civilians/appearance.gd")
# Stable identity order below is shared by the before and after runs.
const IDS := [0,1,2,3,4,5,6,7,200,201,16,17,18,19,20,21,22,23,216,217,
	176,177,178,179,180,181,382,184,185,186,187,188,189,390,192,193,194,195,196,397]

func _initialize() -> void:
	render.call_deferred()

func render() -> void:
	var output := OS.get_cmdline_user_args()[-1]
	DirAccess.make_dir_recursive_absolute(output)
	root.size = Vector2i(1350,315)
	root.content_scale_size = Vector2i(1350,315)
	var studio := Node3D.new()
	root.add_child(studio)
	var world := WorldEnvironment.new()
	var ambience := Environment.new()
	ambience.background_mode = Environment.BG_COLOR
	ambience.background_color = Color("#b4b6c1")
	ambience.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	ambience.ambient_light_color = Color("#e6ebe7")
	ambience.ambient_light_energy = .56
	world.environment = ambience
	studio.add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-39,-28,0)
	sun.light_energy = .75
	sun.shadow_enabled = true
	studio.add_child(sun)
	var floor_mesh := PlaneMesh.new()
	floor_mesh.size = Vector2(26,35)
	var floor_surface := MeshInstance3D.new()
	floor_surface.mesh = floor_mesh
	var floor_finish := StandardMaterial3D.new()
	floor_finish.albedo_color = Color("#a3abb0")
	floor_finish.roughness = .91
	floor_surface.material_override = floor_finish
	studio.add_child(floor_surface)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 2.45
	studio.add_child(camera)
	camera.position = Vector3(0,1.56,8)
	camera.look_at(Vector3(0,.88,0))
	camera.make_current()
	var people := {}
	for i in Catalog.ZONES.size():
		for p in Catalog.people_at(i):
			people[p.id] = p
	for row in 4:
		var lineup := Node3D.new()
		studio.add_child(lineup)
		for j in 10:
			var id: int = IDS[row*10+j]
			var npc := Appearance.new()
			npc.fit(people[id])
			npc.position.x = (float(j)-4.5)*.995
			npc.rotation.y = (-.27+.11*(j%4))
			lineup.add_child(npc)
			npc.pose(.08,0.0,0,0.0,0.0)
			var label := Label3D.new()
			label.text = "%03d" % id
			label.font_size = 30
			label.outline_size = 11
			label.position = Vector3(npc.position.x,.09,.63)
			lineup.add_child(label)
		await process_frame
		await RenderingServer.frame_post_draw
		var art := root.get_texture().get_image()
		if art.save_png(output.path_join("cast-%d.png"%row))!=OK:
			quit(1)
			return
		lineup.free()
	print("Rendered all 40 outfits with the real character rig")
	quit()
