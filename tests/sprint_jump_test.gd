extends SceneTree

var arena: Node
var actor: SandboxHero
var controls: SandboxInput
var failures: PackedStringArray = []
var min_launch_ratio := 1.0
var min_return_speed := INF
var min_charge_time := INF
var max_speed := 0.0
var first_landing := &""

func _initialize() -> void:
	call_deferred(&"run")

func tick(count := 1) -> void:
	for i in count:
		await physics_frame

func planar() -> float:
	var real := actor.get_real_velocity()
	return Vector2(real.x,real.z).length()

func flag(value: bool, label: String) -> void:
	if not value:
		failures.append(label)

func repeat_jump(run_index: int) -> void:
	arena.reset_player()
	actor.position = Vector3(0,.035,-20.0)
	await tick(7)
	controls.stick = Vector2.UP
	controls.touch_running = true
	var elapsed := 0.0
	var high_speed_time := 0.0
	var biped_speed := 0.0
	var transition := false
	for i in 185:
		await tick()
		elapsed += 1.0/60
		if not actor.quad_active:
			biped_speed = maxf(biped_speed,planar())
			if planar()>=actor.tuning.quad_entry_speed:
				high_speed_time += 1.0/60
		transition = transition or actor.graph.current==&"bipedal_to_feral_transition"
		if actor.quad_active and actor.graph.quad_mix>.96 and planar()>=9.6:
			break
	max_speed = maxf(max_speed,planar())
	min_charge_time = minf(min_charge_time,high_speed_time)
	flag(transition and elapsed>=1.55 and biped_speed>=5.65 and planar()>=9.6,"charged feral stride %d" % run_index)
	var before := planar()
	controls.push(&"jump")
	for i in 18:
		await tick()
		if not actor.is_on_floor():
			break
	var launch_speed := planar()
	min_launch_ratio = minf(min_launch_ratio,launch_speed/maxf(.1,before))
	flag(actor.airborne and not actor.is_on_floor() and actor.quad_active and launch_speed>=.90*before,
		"jump preserves feral state and 90%% of horizontal velocity %d" % run_index)
	var release := run_index%4==3
	if release:
		controls.touch_running = false
	for i in 78:
		await tick()
		if actor.is_on_floor() and not actor.airborne:
			break
	flag(actor.is_on_floor() and actor.quad_active!=release,"landing follows held or released sprint %d" % run_index)
	if not release:
		min_return_speed = minf(min_return_speed,planar())
		flag(actor.graph.current==&"feral_jump_landing" and planar()>=before*.90,"landing resumes feral gait without recharging %d" % run_index)
		first_landing = actor.graph.current
	controls.stick = Vector2.ZERO
	controls.touch_running = false

func run() -> void:
	arena = load("res://scenes/sandbox/sandbox.tscn").instantiate()
	root.add_child(arena)
	actor = arena.hero
	controls = arena.control
	arena.settings.sound = false
	arena.settings.effects = false
	for i in 100:
		await repeat_jump(i+1)
		if not failures.is_empty():
			break
	arena.reset_player()
	actor.position = Vector3(-8.1,.035,-20)
	await tick(7)
	controls.stick = Vector2.UP
	controls.touch_running = true
	var ever_feral := false
	for i in 265:
		await tick()
		ever_feral = ever_feral or actor.quad_active
	flag(ever_feral and actor.position.z<7.25 and not actor.quad_active and planar()<.2,
		"high-speed wall impact stops the run and clears feral state")
	print("100 sprint-jump repetitions · %s · sustained charge %.2f s · max %.2f m/s · launch retention %.1f%% · min held landing %.2f m/s · %s" % [
		"PASS" if failures.is_empty() else str(failures),min_charge_time,max_speed,min_launch_ratio*100,min_return_speed,first_landing])
	quit(0 if failures.is_empty() else 1)
