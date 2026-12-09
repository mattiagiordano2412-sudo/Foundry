extends SceneTree
# Native shop input replay using the story wrapper. Does not fabricate completion.
const Progress := preload("res://scripts/story/prologue_progress.gd")
const State := Progress.Chapter
const Run := preload("res://scripts/missions/shop_robbery.gd")
var failures := 0
var world: Node
func _initialize() -> void: run.call_deferred()

func expect(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL "),label)
	failures+=int(not ok)

func frames(n: int) -> void:
	for _i: int in range(n):
		await physics_frame

func key() -> void:
	var press := InputEventScreenTouch.new()
	press.index = 9
	press.position = world.hud.mission_button().get_center()
	press.pressed = true
	root.push_input(press,true)
	await frames(2)
	press=press.duplicate()
	press.pressed=false
	root.push_input(press,true)
	await frames(2)

func walk(goal: Vector3, tolerance: float, interrupt_on_cinematic := false) -> bool:
	for i in range(500):
		if interrupt_on_cinematic and world.shop_robbery.cinematic_active():
			world.control.stick=Vector2.ZERO
			return true
		var p: Vector3=world.hero.global_position
		var offset:=Vector2(goal.x-p.x,goal.z-p.z)
		if offset.length()<tolerance:
			world.control.stick=Vector2.ZERO
			return true
		var dir:=Vector3(offset.x,0,offset.y).normalized().rotated(Vector3.UP,-float(world.camera.yaw))
		world.control.stick=-Vector2(dir.x,dir.z)*clampf(offset.length(),.27,.85)
		await physics_frame
	world.control.stick=Vector2.ZERO
	print("WALK_FAILED ",world.hero.global_position," -> ",goal)
	return false

func run() -> void:
	root.size=Vector2i(1280,720)
	root.content_scale_size=Vector2i(1280,720)
	var arg := OS.get_cmdline_user_args()
	var readback := "--readback" in arg
	if not readback:
		if FileAccess.file_exists(Progress.SAVE_PATH) or Progress.unlock_island() != OK:
			expect(false, "expected writable isolated profile")
			quit(1)
			return
	var main:=load(Progress.WORLD) as PackedScene
	world=main.instantiate()
	world.settings=world.settings.duplicate()
	world.settings.sound=false
	root.add_child(world)
	current_scene=world
	await frames(6)
	world.control.desktop=false
	world.hud.desktop=false
	var chapter: Node3D=world.chapter
	var shop: Node3D=world.shop_robbery
	if not is_instance_valid(chapter) or not is_instance_valid(shop):
		expect(false,"chapter and Pine Fuel exist")
		quit(failures)
		return
	if readback:
		var disk: int = Progress.read_chapter().stage
		print("READBACK venue=%s disk=%s live=%s shop=%s controls_blocked=%s" % [shop.name, State.keys()[disk], State.keys()[chapter.phase], Run.Phase.keys()[shop.phase], world.control.blocked])
		quit(int(disk != chapter.phase or shop.phase != Run.Phase.DORMANT or world.control.blocked))
		return
	var entry: Vector3=shop.world_point(&"entry")
	expect(shop.name==&"FuelShopRobbery","installed encounter is Pine Fuel")
	chapter.checkpoint(State.ROBBERY,entry)
	chapter.caption_time=0.0
	world.hero.reset_at(entry+Vector3.UP*.1)
	await frames(6)
	await key()
	expect(shop.phase==Run.Phase.WITNESS,"actual mission HUD touch starts story robbery at the shop")
	if shop.phase != Run.Phase.WITNESS:
		quit(failures+1)
		return
	for i in range(shop.route.size()-2,-1,-1):
		if shop.cinematic_active():
			break
		await walk(shop.route[i],.5,true)
	if not shop.cinematic_active():
		await walk(shop.to_global(Vector3(0,.15,1.3)),.45,true)
	expect(shop.cinematic_active() or shop.phase==Run.Phase.INTERVENE,"walking from outside the shop reaches the existing cinema trigger")
	for _i in range(310):
		if shop.phase!=Run.Phase.WITNESS:
			break
		await physics_frame
	expect(shop.phase==Run.Phase.INTERVENE and not world.control.blocked,"camera sequence ends and gameplay controls return")
	var near: Vector3=shop.suspect.global_position+shop.global_basis.z*1.04
	if not shop.can_stop(world.hero.global_position,true,false):
		await walk(near,.50)
	expect(shop.can_stop(world.hero.global_position,true,false),"approaching the suspect exposes the action without editing phase")
	if shop.can_stop(world.hero.global_position,true,false):
		await key()
		expect(shop.phase==Run.Phase.GRAPPLE,"actual HUD action touch enters the struggle")
		if "--abandon" in arg:
			world.reset_player()
			var disk: int = Progress.read_chapter().stage
			print("ABANDON shop=", Run.Phase.keys()[shop.phase], " disk=", State.keys()[disk])
			quit(int(disk != State.ROBBERY or shop.is_engaged()))
			return
		shop.resolved.connect(func(lethal: bool):
			var disk: int = Progress.read_chapter().stage
			print("RESOLVED venue=%s lethal=%s disk=%s" % [shop.name, lethal, State.keys()[disk]])
			if "--cut-now" in arg:
				OS.kill(OS.get_process_id())
		)
		for _j in range(Run.GRAPPLE_TAPS):
			await frames(6)
			await key()
		await frames(7)
		expect(Progress.read_chapter().stage==State.RETURN and shop.witness.current_clip==&"film","real repeated Godot touch input resolves and saves return while the witness films")
	world.queue_free()
	await process_frame
	print("PINE_FUEL_INPUT failures=",failures)
	quit(failures)
