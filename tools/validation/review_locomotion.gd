extends SceneTree

var actor: SandboxHero
var control: SandboxInput
var view: Camera3D
var hud: SandboxHUD
var stick_active := false
var stick_position := Vector2.ZERO
var output := ""
var notes := PackedStringArray()
var record_sequences := false
var clip := ""
var clip_tick := 0
var clip_rear := false

func start_clip(name: String, rear := false) -> void:
	clip = name
	clip_tick = 0
	clip_rear = rear
	if record_sequences:
		DirAccess.make_dir_recursive_absolute(output.path_join(clip))


func _initialize() -> void:
	call_deferred(&"run")

func wait_ticks(count: int) -> void:
	for i in count:
		await physics_frame
		if record_sequences and not clip.is_empty():
			if clip_tick%5==0:
				position_camera(clip_rear)
				RenderingServer.force_draw()
				root.get_texture().get_image().save_jpg(output.path_join(clip).path_join("%03d.jpg" % (clip_tick/5)),.86)
			clip_tick += 1

func touch(point: Vector2, pointer: int, down: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = pointer
	event.position = point
	event.pressed = down
	root.push_input(event,true)

func joystick(axis: Vector2) -> void:
	if not axis.is_zero_approx():
		var position := hud.joy_home+axis.normalized()*(.13+.87*axis.length())*61.0
		if not stick_active:
			touch(hud.joy_home,0,true)
			stick_active = true
			stick_position = hud.joy_home
		var drag := InputEventScreenDrag.new()
		drag.index = 0
		drag.position = position
		drag.relative = position-stick_position
		root.push_input(drag,true)
		stick_position = position
	elif stick_active:
		touch(stick_position,0,false)
		stick_active = false

func tap(action: StringName) -> void:
	var p: Vector2 = hud.buttons[action][0]
	touch(p,1,true)
	touch(p,1,false)

func position_camera(rear: bool) -> void:
	var p := actor.global_position
	view.position = p+(Vector3(1.05,1.40,-3.15) if rear else Vector3(3.12,1.52,-1.34)).rotated(Vector3.UP,actor.rotation.y)
	view.look_at(p+Vector3.UP*.83)

func frame(label: String, rear := false) -> void:
	position_camera(rear)
	RenderingServer.render_loop_enabled = true
	await RenderingServer.frame_post_draw
	RenderingServer.render_loop_enabled = record_sequences
	var v := actor.get_real_velocity()
	notes.append("%s | %.2fm/s | %s | four-paw blend %.2f | ground %s" % [label,Vector2(v.x,v.z).length(),actor.graph.current,actor.graph.quad_mix,actor.is_on_floor()])
	var error := root.get_texture().get_image().save_png(output.path_join(label+".png"))
	if error!=OK:
		printerr("Capture failed: ",label)
		quit(1)

func sprint() -> void:
	joystick(Vector2.UP)
	tap(&"run")
	await wait_ticks(30)
	await frame("05_biped_sprint")
	var entered := false
	for i in 200:
		await wait_ticks(1)
		if actor.graph.current==&"bipedal_to_feral_transition":
			entered = true
			break
	if not entered:
		printerr("No biped to feral transition in the capture")
		quit(1)
		return
	await frame("06_transition_start")
	await wait_ticks(7)
	await frame("07_transition_middle")
	await wait_ticks(15)
	await frame("08_four_paws")
	tap(&"jump")
	await wait_ticks(12)
	await frame("09_four_paw_jump",true)
	for i in 100:
		await wait_ticks(1)
		if actor.is_on_floor():
			break
	await frame("12_landing",true)

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		quit(1)
		return
	output = args[0]
	record_sequences = "--sequence" in args
	RenderingServer.render_loop_enabled = record_sequences
	DirAccess.make_dir_recursive_absolute(output)
	root.size = Vector2i(640,360) if record_sequences else Vector2i(960,540)
	root.content_scale_size = Vector2i(960,540)
	var arena: Node = load("res://scenes/sandbox/sandbox.tscn").instantiate()
	arena.initial_training = 0
	root.add_child(arena)
	actor = arena.hero
	control = arena.control
	arena.settings.sound = false
	arena.settings.effects = false
	arena.spawner.clear()
	hud = arena.hud
	control.desktop = false
	hud.desktop = false
	hud.modulate.a = 0.0
	view = Camera3D.new()
	view.fov = 43.0
	arena.add_child(view)
	view.make_current()
	actor.reset_at(Vector3(0,.035,-20))
	await wait_ticks(12)
	start_clip("01-passo-e-svolta",true)
	joystick(Vector2.UP*.30)
	await wait_ticks(22)
	await frame("01_early_slow_walk")
	await wait_ticks(8)
	await frame("02_later_slow_walk",true)
	joystick(Vector2.UP)
	await wait_ticks(24)
	await frame("03_normal_walk")
	joystick(Vector2.DOWN)
	await wait_ticks(12)
	await frame("04_about_turn")
	clip = ""
	actor.reset_at(Vector3(0,.035,-20))
	joystick(Vector2.ZERO)
	await wait_ticks(10)
	start_clip("02-sprint-e-salto")
	await sprint()
	clip = ""
	actor.reset_at(Vector3(0,.035,-20))
	tap(&"run")
	joystick(Vector2.UP)
	await wait_ticks(30)
	start_clip("03-attacco-in-movimento")
	tap(&"attack")
	await wait_ticks(10)
	await frame("10_strike_while_moving")
	await wait_ticks(8)
	await frame("11_strike_followthrough")
	var report := FileAccess.open(output.path_join("movement.txt"),FileAccess.WRITE)
	if report==null:
		quit(1)
		return
	report.store_string("\n".join(notes)+"\n")
	report.close()
	print("\n".join(notes))
	quit()
