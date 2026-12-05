extends SceneTree
var world: Node
var failures:=0
func _initialize() -> void:
	run.call_deferred()
func expect(ok: bool, label_name: String) -> void:
	print(("PASS " if ok else "FAIL "),label_name)
	failures+=int(not ok)
func run() -> void:
	change_scene_to_file("res://scenes/island/unhinged.tscn")
	await scene_changed
	world=current_scene
	world.settings.sound=false
	world.civilians.clock_rate=0.0
	var hubs: Array[Node]=world.island.find_children("Transit*_District_Atelier","Node3D",false,false)
	expect(hubs.size()==3,"three project sites load with the single city")
	if hubs.size()!=3:
		quit(failures)
		return
	await physics_frame
	await physics_frame
	var state: PhysicsDirectSpaceState3D=world.stage.get_world_3d().direct_space_state
	var traveled:=0.0
	var queries:=0
	var misses:=0
	for work in hubs:
		for sections: Array in work.get_meta("atelier_clearance"):
			var a: Vector3=work.to_global(sections[0])
			var b: Vector3=work.to_global(sections[1])
			for i in 12:
				var p:=a.lerp(b,(i+.5)/12.0)
				var floor_hit:=state.intersect_ray(PhysicsRayQueryParameters3D.create(p,p-Vector3.UP*1.6,1))
				var obstacle:=state.intersect_ray(PhysicsRayQueryParameters3D.create(p+Vector3.UP*1.21,p+Vector3.UP*.08,1))
				queries+=1
				var invalid: bool=floor_hit.is_empty() or not obstacle.is_empty() or world.island.is_road_lane(Vector2(p.x,p.z),.14)
				if invalid:
					print("CLEARANCE ",p," ground ",floor_hit.get("position")," wall ",obstacle.get("position"))
				misses+=int(invalid)
			world.hero.global_position=a
			world.hero.velocity=Vector3.ZERO
			for i in 8:await physics_frame
			var reached:=false
			for i in 580:
				var remaining: Vector3=b-world.hero.global_position
				var local:=Vector3(remaining.x,0,remaining.z).rotated(Vector3.UP,-world.camera.yaw)
				if local.length()<.36:
					reached=true
					break
				world.control.stick=-Vector2(local.x,local.z).normalized()*minf(1.0,local.length()+.46)
				await physics_frame
			world.control.stick=Vector2.ZERO
			if not reached:
				for i in world.hero.get_slide_collision_count():
					var hit: KinematicCollision3D=world.hero.get_slide_collision(i)
					print("OBSTRUCTION ",hit.get_collider().get_path()," norm ",hit.get_normal())
			expect(reached,"reach %s from %s with player input" % [b,a])
			if reached:
				traveled+=a.distance_to(b)
	expect(queries>=84 and misses==0,"actual walking surfaces clear: %d / %d, %.1f m" % [queries-misses,queries,traveled])
	var drawn := 0
	for hub in hubs:
		drawn+=hub.get_meta("atelier_landmarks").size()
	expect(drawn==3 and world.civilians.all_activity_sites.has("Atrio degli Studi"),"distinct local uses connect to world venues")
	print("WORKFRONTS_RESULT failures=",failures)
	unload_current_scene()
	await process_frame
	quit(failures)
