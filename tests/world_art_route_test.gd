extends "res://tests/west_connections_test.gd"

func run() -> void:
	change_scene_to_file("res://scenes/island/unhinged.tscn")
	await scene_changed
	scene = current_scene
	scene.settings.sound = false
	scene.control.desktop = false
	await frames(24)
	var island: Node3D = scene.island
	var new_walk: PackedVector2Array = island.get_meta("estuary_walk",PackedVector2Array())
	expect(new_walk.size()>12,"estuary has a continuous planted path in the playable world")
	if new_walk.size()>12:
		var outer := island.smooth_route(island.TRAILS[4],false) as PackedVector2Array
		var shared := island.coast_slice(outer,Vector2(-246,1149),new_walk[0]) as PackedVector2Array
		var full := shared.duplicate()
		full.append_array(new_walk)
		var start: Vector2 = full[0]
		scene.hero.reset_at(island.at(start)+Vector3.UP*.04)
		await frames(12)
		expect(await walk_west(full),"walk continuously from the old canal trail into the estuary")
		full.reverse()
		expect(await walk_west(full),"return from the planted stretch to the old canal trail")
	if scene.get("day_night"):
		scene.day_night.set_hour(21.25)
		await frames(5)
		expect(is_instance_valid(scene.day_night.spill_map),"regional street-lamp spill runs with the existing night cycle")
	unload_current_scene()
	await frames(6)
	quit(failures)
