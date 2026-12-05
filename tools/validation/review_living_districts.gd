extends SceneTree

const Population := preload("res://scripts/civilians/population.gd")
const SHOTS := [
	["res://scenes/hood/pine_creek_hood.tscn",19,"pine-fuel"],
	["res://scenes/hood/pine_creek_hood.tscn",22,"hood-botteghe"],
	["res://scenes/hood/pine_creek_hood.tscn",23,"hood-campetto"],
	["res://scenes/island/unhinged.tscn",0,"metropoli-viale"],
	["res://scenes/island/unhinged.tscn",2,"metropoli-marina"],
]
var output := ""
var metadata := PackedStringArray(["place,hour,ward,local_people,active,dt_90_ms"])
var images := 0

func _initialize() -> void:
	run.call_deferred()

func frames(count: int) -> void:
	for step in count:
		await physics_frame

func run() -> void:
	output = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(output)
	root.size = Vector2i(1050,590)
	root.content_scale_size = Vector2i(1050,590)
	for shot in SHOTS:
		if not current_scene or current_scene.scene_file_path!=shot[0]:
			change_scene_to_file(shot[0])
			await scene_changed
		var scene := current_scene
		scene.settings.sound = false
		scene.hud.hide()
		scene.hero.hide()
		var pop: Population = scene.civilians
		pop.clock_rate = 0
		var ward := {}
		for option in pop.wards:
			if option.key==shot[1]:
				ward = option
		if ward.is_empty():
			continue
		var point: Vector2 = ward.route[0].lerp(ward.route[1],.47)
		var altitude := 0.0
		if pop.terrain.has_method("ground"):
			altitude = float(pop.terrain.ground(point))
		var focus := Vector3(point.x,altitude,point.y)
		var corridor: PackedVector2Array = ward.route
		var axis := corridor[0].direction_to(corridor[1])
		var direction := Vector3(axis.x,0,axis.y)
		var view := Camera3D.new()
		scene.add_child(view)
		for hour in [8.5,17.0]:
			for person in pop.active.values():
				person.queue_free()
			pop.active.clear()
			await frames(2)
			Population.memory.clear()
			scene.hero.reset_at(focus+Vector3.UP*.15)
			pop.warm = true
			pop.set_local_hour(hour)
			view.position = focus+Vector3.UP*2.7-direction*7.0+direction.cross(Vector3.UP)*4.0
			view.look_at(focus+direction*3.0+Vector3.UP*.56)
			view.fov = 58.0
			view.make_current()
			await frames(45)
			var count := 0
			for person in pop.active.values():
				count += int(person.identity.get("visit_ward",person.identity.ward)==ward.key)
			if pop.district_details.fixed.has(ward.key):
				var plate: Node3D = pop.district_details.fixed[ward.key]
				var p := plate.global_position
				view.position = p+Vector3.UP*2.22-direction*3.35+direction.cross(Vector3.UP)*4.25
				view.look_at(p+direction*3.1+Vector3.UP*.55)
			var samples: Array[float] = []
			for i in 12:
				var previous := Time.get_ticks_usec()
				await process_frame
				samples.append(float(Time.get_ticks_usec()-previous)*.001)
			samples.sort()
			metadata.append("%s,%.1f,%d,%d,%d,%.2f" % [shot[2],hour,ward.key,count,pop.active.size(),samples[10]])
			await RenderingServer.frame_post_draw
			var frame := root.get_texture().get_image()
			var name_value := "%s-%02d.png" % [shot[2],floori(hour)]
			if frame.save_png(output.path_join(name_value))==OK:
				images += 1
		view.queue_free()
		await process_frame
	var file := FileAccess.open(output.path_join("district-views.csv"),FileAccess.WRITE)
	if file:
		file.store_string("\n".join(metadata)+"\n")
		file.close()
	print("DISTRICT_REVIEW views=",images)
	quit(0 if images==10 else 1)
