extends SceneTree
# Run: godot --headless --path . --script tests/port_heist_test.gd -- --island-mobile --empty
const Run := preload("res://scripts/missions/heist_run.gd")
var failures := 0
var world: Node

func _initialize() -> void: run.call_deferred()

func expect(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL "), label)
	failures+=int(not ok)

func place(point: Vector3) -> void:
	world.hero.reset_at(point+Vector3.UP*.15)
	await physics_frame
	await physics_frame

func tap() -> void:
	var event := InputEventScreenTouch.new()
	event.index=10
	event.position=world.hud.mission_button().get_center()
	event.pressed=true
	root.push_input(event,true)
	await physics_frame
	var released := event.duplicate() as InputEvent
	released.pressed=false
	root.push_input(released,true)
	await physics_frame
	await physics_frame

func key() -> void:
	var event := InputEventKey.new()
	event.physical_keycode=KEY_G
	event.pressed=true
	root.push_input(event,true)
	await physics_frame
	var released := event.duplicate() as InputEvent
	released.pressed=false
	root.push_input(released,true)
	await physics_frame
	await physics_frame

func walk(goal: Vector3, tolerance: float = .85) -> bool:
	var next := Vector2(goal.x,goal.z)
	for i in 700:
		var at: Vector3=world.hero.global_position
		var point:=Vector2(at.x,at.z)
		if point.distance_to(next)<tolerance:
			world.control.stick=Vector2.ZERO
			return true
		var dir:=point.direction_to(next)
		var steer:=Vector3(dir.x,0,dir.y).rotated(Vector3.UP,-world.camera.yaw)
		world.control.stick=-Vector2(steer.x,steer.z)
		await physics_frame
	world.control.stick=Vector2.ZERO
	print("WALK_FAILED ",world.hero.global_position," -> ",goal)
	for i in world.hero.get_slide_collision_count():
		var hit: KinematicCollision3D = world.hero.get_slide_collision(i)
		if hit.get_collider() is Node:
			print("WALK_CONTACT ",hit.get_collider().get_path()," / ",hit.get_position())
	return false

func run() -> void:
	root.size=Vector2i(1280,720)
	root.content_scale_size=Vector2i(1280,720)
	change_scene_to_file("res://scenes/island/unhinged.tscn")
	await scene_changed
	world=current_scene
	world.settings.sound=false
	world.control.desktop=false
	world.hud.desktop=false
	await physics_frame
	await physics_frame
	var heist: Run=world.heist
	expect(is_instance_valid(heist),"mission loaded in the actual unified island scene")
	if heist==null: quit(failures); return
	expect(world.minimap.objective==heist.objective,"port offer marked in the existing minimap")
	var space: PhysicsDirectSpaceState3D=world.stage.get_world_3d().direct_space_state
	for p: Vector3 in heist.points:
		var hit:=space.intersect_ray(PhysicsRayQueryParameters3D.create(p+Vector3.UP*.45,p-Vector3.UP*.48,1))
		expect(not hit.is_empty() and hit.normal.y>.65,"site attached to a walkable port surface: %s" % p)
	await key()
	expect(heist.phase==Run.Phase.OFFER,"cannot accept remotely")
	await place(heist.points[0])
	expect(not heist.can_interact(heist.points[0],false),"cannot interact while driving")
	expect(world.hud.mission_brief.size()==3 and world.hud.mission_brief[2]=="Accetta","touch button appears near the start")
	await tap()
	expect(heist.phase==Run.Phase.PICKUP,"accept via actual touch input")
	world.reset_player()
	expect(heist.phase==Run.Phase.FAILED,"player respawn releases an in-progress heist")
	await place(heist.points[0])
	await key()
	expect(heist.phase==Run.Phase.PICKUP,"keyboard restarts the same mission after failure")
	await place(heist.points[1])
	await tap()
	expect(heist.phase==Run.Phase.ESCAPE,"cargo at the depot starts extraction countdown")
	var time_left:=heist.remaining
	world.handle("pause")
	await physics_frame
	await physics_frame
	expect(is_equal_approx(time_left,heist.remaining),"pause freezes the extraction countdown")
	world.handle("pause")
	await physics_frame
	heist.advance(heist.limit)
	expect(heist.phase==Run.Phase.FAILED,"expiry drops the cargo and allows a clean retry")
	await place(heist.points[0])
	await tap()
	var land: Node=world.island
	var approach: PackedVector3Array=land.get_node("PortInlandFrontages").get_meta("port_route")
	var connected := true
	for i in range(6,approach.size()):
		connected=(await walk(approach[i])) and connected
	connected=(await walk(heist.points[1])) and connected
	expect(connected,"walk from Retificio to Deposito without teleporting between objectives")
	await tap()
	expect(heist.phase==Run.Phase.ESCAPE,"picked up cargo after walking the actual quay")
	var returns := true
	for i in range(approach.size()-1,4,-1):
		returns=(await walk(approach[i])) and returns
	returns=(await walk(heist.points[2])) and returns
	expect(returns,"extraction can be reached along the existing quay")
	await tap()
	expect(heist.phase==Run.Phase.COMPLETE and world.minimap.objective==null,"delivery finishes once and removes the minimap marker")
	expect(not heist.press(heist.points[2],true),"cannot duplicate mission completion")
	print("PORT_HEIST_RESULT failures=",failures)
	quit(failures)
