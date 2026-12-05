extends SceneTree

var actor: SandboxHero
var control: SandboxInput
var view: Camera3D
var output := ""
var notes := PackedStringArray()

func _initialize() -> void:
	call_deferred(&"run")

func wait_ticks(count: int) -> void:
	for i in count:
		await physics_frame

func frame(label: String) -> void:
	var p := actor.global_position
	view.position = p+Vector3(3.12,1.52,-1.34)
	view.look_at(p+Vector3.UP*.83)
	await RenderingServer.frame_post_draw
	var v := actor.get_real_velocity()
	notes.append("%s | %.2fm/s | %s | four-paw blend %.2f | ground %s" % [label,Vector2(v.x,v.z).length(),actor.graph.current,actor.graph.quad_mix,actor.is_on_floor()])
	var error := root.get_texture().get_image().save_png(output.path_join(label+".png"))
	if error!=OK:
		printerr("Capture failed: ",label)
		quit(1)

func sprint() -> void:
	control.stick = Vector2.UP
	control.touch_running = true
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
	control.push(&"jump")
	await wait_ticks(12)
	await frame("09_four_paw_jump")

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		quit(1)
		return
	output = args[0]
	DirAccess.make_dir_recursive_absolute(output)
	root.size = Vector2i(960,540)
	root.content_scale_size = Vector2i(960,540)
	var arena: Node = load("res://scenes/sandbox/sandbox.tscn").instantiate()
	arena.initial_training = 0
	root.add_child(arena)
	actor = arena.hero
	control = arena.control
	arena.settings.sound = false
	arena.settings.effects = false
	arena.spawner.clear()
	arena.hud.hide()
	view = Camera3D.new()
	view.fov = 43.0
	arena.add_child(view)
	view.make_current()
	actor.reset_at(Vector3(0,.035,-20))
	await wait_ticks(12)
	control.stick = Vector2.UP*.30
	await wait_ticks(22)
	await frame("01_early_slow_walk")
	await wait_ticks(8)
	await frame("02_later_slow_walk")
	control.stick = Vector2.UP
	await wait_ticks(24)
	await frame("03_normal_walk")
	control.stick = Vector2.DOWN
	await wait_ticks(12)
	await frame("04_about_turn")
	actor.reset_at(Vector3(0,.035,-20))
	control.stick = Vector2.ZERO
	await wait_ticks(10)
	await sprint()
	actor.reset_at(Vector3(0,.035,-20))
	control.touch_running = false
	control.stick = Vector2.UP
	await wait_ticks(30)
	control.push(&"attack")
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
