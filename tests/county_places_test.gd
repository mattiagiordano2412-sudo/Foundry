extends SceneTree
const Sites := preload("res://scripts/island/county_places.gd")
var world: Node
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func expect(ok: bool,msg: String) -> void:
	print(("PASS " if ok else "FAIL "),msg)
	failures+=int(not ok)

func walk(goal: Vector3,max_ticks := 660) -> bool:
	for i in max_ticks:
		var remaining: Vector3=goal-world.hero.global_position
		var local:=Vector3(remaining.x,0,remaining.z).rotated(Vector3.UP,-world.camera.yaw)
		if local.length()<.31:
			world.control.stick=Vector2.ZERO
			return true
		world.control.stick=-Vector2(local.x,local.z).normalized()*minf(1.0,local.length()+.46)
		await physics_frame
	world.control.stick=Vector2.ZERO
	print("WALK_STALL goal ",goal," actual ",world.hero.global_position)
	for i in world.hero.get_slide_collision_count():
		var hit: KinematicCollision3D=world.hero.get_slide_collision(i)
		print(" obstruction ",hit.get_collider().get_path()," norm ",hit.get_normal())
	return false

func leg(parent: Node3D,path: Array[Vector3]) -> bool:
	world.hero.global_position=parent.to_global(path[0])+Vector3.UP*.11
	world.hero.velocity=Vector3.ZERO
	for i in 10: await physics_frame
	for i in range(1,path.size()):
		if not await walk(parent.to_global(path[i])):
			return false
	return true

func run() -> void:
	change_scene_to_file("res://scenes/island/unhinged.tscn")
	await scene_changed
	world=current_scene
	world.settings.sound=false
	world.civilians.clock_rate=0.0
	var town: Node3D=world.outskirts.town
	var hood: Node3D=town.district
	var pine_script:=town.find_child("CountyPine_District_Atelier",true,false)
	var hood_script:=hood.find_child("CountyHood_District_Atelier",true,false)
	expect(is_instance_valid(pine_script) and is_instance_valid(hood_script),"market, repair and ranger spaces in the actual unified scene")
	if not is_instance_valid(pine_script) or not is_instance_valid(hood_script):
		quit(failures)
		return
	expect(await leg(hood,[Vector3(23.6,.02,-46.5),Vector3(27.5,.02,-46.5),Vector3(33.9,.02,-46.5),
		Vector3(31.3,.02,-48.3),Vector3(31.3,.02,-43.1),Vector3(23.6,.02,-46.5)]),"walk homeward and back under the market roof, between real stalls")
	expect(await leg(hood,[Vector3(23.9,.02,-79.75),Vector3(27.6,.02,-79.75),Vector3(34.15,.02,-79.75),
		Vector3(31.5,.02,-79.75),Vector3(24.6,.02,-79.75)]),"enter repair shop through the raised shutter and return")
	expect(await leg(town,[Vector3(24.7,.02,23.9),Vector3(24.04,.02,20.36),Vector3(24.4,.02,17.90),
		Sites.PINE_HOUSE,Vector3(24.33,.02,2.1),Vector3(25.0,.02,-5.7)]),"through-route from lake path across two open ranger doors")
	var floor_samples:=0
	var blocked:=0
	var space: PhysicsDirectSpaceState3D=world.stage.get_world_3d().direct_space_state
	for site in [pine_script,hood_script]:
		for ribbon: Array in site.get_meta("atelier_clearance"):
			var a: Vector3=site.to_global(ribbon[0])
			var b: Vector3=site.to_global(ribbon[1])
			for i in 12:
				var p:=a.lerp(b,(i+.5)/12.0)
				var hit:=space.intersect_ray(PhysicsRayQueryParameters3D.create(p,p-Vector3.UP,1))
				var volume:=space.intersect_ray(PhysicsRayQueryParameters3D.create(p+Vector3.UP*1.22,p+Vector3.UP*.08,1))
				floor_samples+=1
				blocked+=int(hit.is_empty() or not volume.is_empty() or world.island.is_road_lane(Vector2(p.x,p.z),.14))
	expect(floor_samples>=60 and blocked==0,"ground, pedestrian clearance and separation from lanes: %d samples, %d blocked" % [floor_samples,blocked])
	var venues: Dictionary=world.civilians.all_activity_sites
	expect(venues.has("Mercato del Ponte") and venues.has("Casa del Parco") and venues.size()>world.civilians.activity_sites.size(),
		"new civilian venues supplement previous neighborhood routes")
	print("COUNTY_PLACE_RESULT failures=",failures)
	unload_current_scene()
	await process_frame
	quit(failures)
