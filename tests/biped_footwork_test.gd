extends SceneTree

var failed := 0

func _initialize() -> void:
	call_deferred(&"run")

func tick(count: int) -> void:
	for i in count:
		await physics_frame

func check(value: bool, label: String) -> void:
	print(("PASS " if value else "FAIL ")+label)
	failed += int(not value)

func run() -> void:
	var arena: Node = load("res://scenes/sandbox/sandbox.tscn").instantiate()
	root.add_child(arena)
	var actor: SandboxHero = arena.hero
	var control: SandboxInput = arena.control
	arena.settings.sound = false
	arena.settings.effects = false
	actor.position = Vector3(0,.035,-20)
	await tick(12)
	control.touch_running = false
	control.stick = Vector2.UP*.30
	await tick(44)
	var start := actor.position
	var planted_frames := 0
	var ankle := actor.ankles[0]
	var foot_start := actor.graph.skeleton.get_bone_global_pose(ankle).origin
	var travel := 0.0
	var stance_slip := 0.0
	var slip_samples := 0
	for i in 90:
		await tick(1)
		planted_frames += int(actor.planted.has(true))
		var phase := fposmod(actor.graph.gait_phase,1.0)
		if actor.planted[0] and phase>.16 and phase<.39:
			var foot := actor.graph.skeleton.to_global(actor.graph.skeleton.get_bone_global_pose(ankle).origin)
			stance_slip += Vector2(foot.x-actor.foot_anchors[0].x,foot.z-actor.foot_anchors[0].z).length()
			slip_samples += 1
		travel = maxf(travel,actor.graph.skeleton.get_bone_global_pose(ankle).origin.distance_to(foot_start))
	print("Slow walk middle stance: ",stance_slip/maxi(1,slip_samples)," m mean world drift over ",slip_samples," samples")
	check(slip_samples>=6 and stance_slip/maxi(1,slip_samples)<.005, "slow stance average drift stays below 5 mm")
	var blend: float = actor.graph.tree.get("parameters/Locomotion/blend_amount")
	print("biped slow input: ",actor.position.distance_to(start)," blend ",blend," plant ticks ",planted_frames," foot travel ",travel)
	check(actor.position.distance_to(start)>.60 and blend>.80 and planted_frames>20 and travel>.08,
		"small touch input moves on visible supported footfalls, not the idle pose")
	control.stick = Vector2.UP
	await tick(36)
	control.stick = Vector2.DOWN
	var authored_pivot := false
	var stepped_during_pivot := false
	for i in 45:
		await tick(1)
		if actor.graph.current==&"pivot_180":
			authored_pivot = authored_pivot or not actor.graph.upper_only
			stepped_during_pivot = stepped_during_pivot or (actor.graph.upper_only and actor.velocity.z<-.60)
	check(authored_pivot and stepped_during_pivot,"180 turn plants first, then resumes steps while moving before its clip ends")
	quit(0 if failed==0 else 1)
