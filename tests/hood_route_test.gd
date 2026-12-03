extends SceneTree

var town: Node
var hero: SandboxHero
var control: SandboxInput
var failures := 0
var metres := 0.0
var output := ""

const LINK := [Vector2(0,8),Vector2(0,-24),Vector2(0,-48),Vector2(0,-52),Vector2(-1,-57),Vector2(-4,-62),
	Vector2(-10,-67),Vector2(-16,-69.5),Vector2(-23,-70),Vector2(-54,-70)]

func _initialize() -> void:
	call_deferred(&"run")

func frames(count: int) -> void:
	for frame in count:
		await physics_frame

func check(condition: bool, label: String) -> void:
	print(("PASS " if condition else "FAIL ")+label)
	if not condition:
		failures += 1

func district(across: float, along: float) -> Vector2:
	return Vector2(-54.0-along,-70.0-across)

func walk(goal: Vector2, tick_budget := 1350) -> bool:
	for tick in tick_budget:
		var here := Vector2(hero.position.x,hero.position.z)
		var remaining := goal-here
		if remaining.length() < .39:
			return true
		var local := Vector3(remaining.x,0,remaining.y).rotated(Vector3.UP,-town.camera.yaw)
		control.stick = -Vector2(local.x,local.z).normalized()*minf(1.0,remaining.length()+.46)
		await physics_frame
		metres += Vector2(hero.position.x,hero.position.z).distance_to(here)
		if hero.position.y < -.35:
			return false
	return false

func leg(label: String, targets: Array) -> bool:
	for target in targets:
		if not await walk(target):
			check(false,"%s at %s, expected %s" % [label,hero.position,target])
			for index in hero.get_slide_collision_count():
				var hit := hero.get_slide_collision(index)
				print(hit.get_collider().get_path()," ",hit.get_position()," normal=",hit.get_normal())
			control.stick = Vector2.ZERO
			return false
	check(true,label)
	return true

func shot(name: String, yaw: float, pitch: float, distance := 4.15) -> void:
	if output.is_empty():
		return
	control.stick = Vector2.ZERO
	town.camera.yaw = yaw
	town.camera.pitch = pitch
	town.camera.distance = distance
	await frames(30)
	# Capture the live player viewport with its normal orbit camera and HUD.
	RenderingServer.force_draw(false)
	await process_frame
	RenderingServer.force_draw(false)
	var image := root.get_texture().get_image()
	check(image != null and image.save_png(output.path_join(name+".png")) == OK,"gameplay screenshot "+name)

func barrier(start: Vector2, finish: Vector2, label: String) -> void:
	var query := PhysicsRayQueryParameters3D.create(Vector3(start.x,1.08,start.y),Vector3(finish.x,1.08,finish.y),1)
	check(not hero.get_world_3d().direct_space_state.intersect_ray(query).is_empty(),label)

func run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--output="):
			output = arg.trim_prefix("--output=")
	if not output.is_empty():
		DirAccess.make_dir_recursive_absolute(output)
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	await scene_changed
	town = current_scene
	hero = town.hero
	control = town.control
	town.settings.sound = false
	await frames(12)
	if not await leg("Pine Creek → road through the forest → Hood",LINK):
		quit(1)
		return
	if not await leg("shopping street and parking bay",[district(0,7.2),district(-1.55,10.6)]):
		quit(1)
		return
	await shot("01-via-del-campo",-1.66,-.13,4.15)
	if not await leg("step-free curb and open gate",[district(-2.6,17.1),district(-5.93,17.1),district(-8.8,17.1),district(-11.0,20.0)]):
		quit(1)
		return
	await shot("02-campetto",-.70,-.09,3.7)
	check(hero.is_on_floor(),"player stands on court")
	barrier(district(-8.3,25),district(-5.8,25),"court fence is solid outside the gate")
	barrier(district(3.43,17),district(3.43,20),"parked car has a solid body")
	barrier(district(6.6,18),district(8.0,18),"minimarket facade is solid")
	barrier(district(0,110.8),district(0,113.1),"street to inaccessible zones is closed")
	if not await leg("court → second block → alley → road",[
		district(-8.8,17.1),district(-5.95,17.1),district(-2.6,17.1),district(-1.3,36.7),
		district(18.5,36.7),district(18.5,7.0),district(1.1,7.0),district(0,.35)]):
		quit(1)
		return
	var back := LINK.duplicate()
	back.reverse()
	back.append(Vector2(town.home.x,town.home.z))
	await leg("Hood → connector → Pine Creek spawn",back)
	control.stick = Vector2.ZERO
	check(hero.is_on_floor() and hero.position.distance_to(town.home)<.62,"continuous return with original player controller")
	print("WALKED_METRES %.2f" % metres)
	unload_current_scene()
	await frames(3)
	quit(failures)
