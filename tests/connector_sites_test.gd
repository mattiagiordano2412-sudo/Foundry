extends SceneTree

var issues := 0

func _initialize() -> void:
	call_deferred(&"run")

func check(passed: bool,label: String) -> void:
	print(("PASS " if passed else "FAIL ")+label)
	issues += int(not passed)

func run() -> void:
	change_scene_to_file("res://scenes/island/unhinged.tscn")
	await scene_changed
	var scene := current_scene
	scene.settings.sound = false
	var land: Node = scene.island
	for i in 12:
		await physics_frame
	var sites: Array = land.connector_sites
	var roads := {}
	check(sites.size()>=7,"all seven reviewed roadside pull-offs remain useful")
	for site in sites:
		var center: Vector2 = site.center
		var entry: Vector2 = site.entry
		var verge: Vector2 = site.verge
		var shoulder := verge-verge.direction_to(entry)*2.1
		if site.title=="SOSTA DEL BOSCO":
			check(center.x>=865.0 and center.y<= -155.0,"forest rest stop stays in the woodland")
		roads[site.road] = true
		check(not land.is_road_lane(center,6.0) and not land.is_road_lane(entry,1.0),
			"new pull-off keeps the road clear: "+str(site.title))
		var connected := true
		for fraction in [0.0,.25,.5,.75,1.0]:
			var p := shoulder.lerp(center,float(fraction))
			var ground: Vector3 = land.at(p)
			var ray := PhysicsRayQueryParameters3D.create(ground+Vector3.UP*.65,ground-Vector3.UP*.48,1)
			connected = connected and not scene.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()
		check(connected,"continuous solid approach: "+str(site.title))
		if connected:
			check(await walk_into_site(scene,land,shoulder,center),"walk from the tarmac onto the rest stop: "+str(site.title))
	check(roads.size()>=4,"pull-offs span four different road links")
	check(land.connector_prop_count>=sites.size()*3,"each pull-off instantiates authored low-poly props")
	var solid := land.get_node_or_null("ConnectorPropCollision") as StaticBody3D
	check(is_instance_valid(solid) and solid.get_child_count()>=sites.size(),"solid roadside props have small collision boxes")
	if is_instance_valid(solid) and solid.get_child_count()>0:
		var shape := solid.get_child(0) as CollisionShape3D
		var point := PhysicsPointQueryParameters3D.new()
		point.position = shape.global_position
		point.collision_mask = 1
		var solids: Array[Dictionary] = scene.get_world_3d().direct_space_state.intersect_point(point,8)
		check(solids.any(func(hit: Dictionary): return hit.collider==solid),"a decorative solid actually blocks passage")
	check(scene.fleet.cars.size()==30,"all original drivable vehicles are still present")
	quit(1 if issues else 0)

func walk_into_site(scene: Node,land: Node,entry: Vector2,center: Vector2) -> bool:
	var start: Vector3 = land.at(entry)
	scene.hero.reset_at(start+Vector3.UP*.075)
	scene.control.stick = Vector2.ZERO
	for settle_frame in 10:
		await physics_frame
	# Budget at a conservative on-foot pace over the actual road-to-pad length.
	var approach_budget := ceili((entry.distance_to(center)/1.4+1.5)*Engine.physics_ticks_per_second)
	for approach_frame in approach_budget:
		var p := Vector2(scene.hero.global_position.x,scene.hero.global_position.z)
		var offset := center-p
		if offset.length()<.32:
			scene.control.stick = Vector2.ZERO
			for grounded_frame in 4:
				await physics_frame
			return scene.hero.is_on_floor()
		var local := Vector3(offset.x,0,offset.y).rotated(Vector3.UP,-scene.camera.yaw)
		scene.control.stick = -Vector2(local.x,local.z).limit_length()
		await physics_frame
	scene.control.stick = Vector2.ZERO
	print("Blocked approach from ",entry," to ",center," at ",scene.hero.global_position)
	return false

