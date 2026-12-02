extends SceneTree

const MAX_CASE_STEPS := 960
const DIRECTIONS := [Vector2.ZERO,Vector2.UP,Vector2.DOWN,Vector2.LEFT,Vector2.RIGHT,
	Vector2(.44,-.68),Vector2(-.64,-.42)]

var arena: Node3D
var actor: SandboxHero
var control: SandboxInput
var random := RandomNumberGenerator.new()
var case_count := 0
var attacks := 0
var contacts := 0
var active_ragdoll_peak := 0
var claw_changes := 0
var last_claw_state := ClawRig.State.RETRACTED
var pause_switches := 0
var failure := ""
var pending_release := -1
var rival_factions := false

func _initialize() -> void:
	call_deferred(&"run")

func exercise(frame: int) -> void:
	if frame==pending_release:
		control.attack_button(8,false)
		pending_release = -1
	if frame%9!=0 or arena.paused:
		return
	match random.randi_range(0,12):
		0, 1, 2: control.push(&"attack")
		3: control.push(&"claws")
		4: control.push(&"jump")
		5: control.touch_running = not control.touch_running
		6, 7: control.stick = DIRECTIONS[random.randi_range(0,DIRECTIONS.size()-1)]
		8:
			if pending_release<0:
				control.attack_button(8,true)
				pending_release = frame+random.randi_range(3,29)
		9:
			control.looking += Vector2(random.randf_range(-32.0,32.0),random.randf_range(-8.0,8.0))
		10: control.stick = Vector2.ZERO
		11, 12: pass

func reset_trial(index: int) -> void:
	arena.handle("reset")
	control.stick = Vector2.ZERO
	pending_release = -1
	var population := (10 if index%2==0 else 20) if rival_factions else 12+12*(index%3)
	var created: int = arena.spawner.rivals(population) if rival_factions else arena.spawner.spawn(population)
	if created!=population:
		failure = "Could not set up population %d" % population
		return
	arena.handle("infinite")
	if index%6==5:
		arena.handle("recovery")
	var target: SandboxDummy = arena.spawner.enemies[0]
	target.position = actor.position+Vector3(.1,0,.79)
	control.push(&"attack")

func audit() -> void:
	if arena.spawner.enemies.size()>arena.settings.max_enemies or not actor.position.is_finite():
		failure = "Invalid scene position or population"
	if not actor.claws.stable() and actor.claws.active_clip==&"":
		failure = "Transient claw state lacks its animation"
	if not actor.combat.active.is_empty() and (not actor.claws.stable() or
		actor.combat.sharp!=(actor.claws.state==ClawRig.State.EXTENDED) or actor.combat.chain>5):
		failure = "Attack, combo depth or blade state disagrees"
	if actor.claws.fraction<0.0 or actor.claws.fraction>1.0 or actor.claws.blades.size()!=4:
		failure = "Blade fraction or mesh count invalid"
	var airborne_bodies := 0
	for enemy: SandboxDummy in arena.spawner.enemies:
		if not is_finite(enemy.health) or not enemy.position.is_finite():
			failure = "Non-finite enemy health or position"
		if enemy.ragdoll.running:
			airborne_bodies += 1
			for body in enemy.ragdoll.bodies:
				if not body.global_position.is_finite() or not body.linear_velocity.is_finite():
					failure = "Non-finite ragdoll transform or velocity"
	active_ragdoll_peak = maxi(active_ragdoll_peak,airborne_bodies)

func run() -> void:
	var frames_to_run := 10800
	var seed_used := 4217
	for argument in OS.get_cmdline_user_args():
		if argument=="--rivals":
			rival_factions = true
		if argument.begins_with("--soak-frames="):
			frames_to_run = maxi(1200,int(argument.get_slice("=",1)))
		if argument.begins_with("--soak-seed="):
			seed_used = int(argument.get_slice("=",1))
	random.seed = seed_used
	arena = load("res://scenes/sandbox/sandbox.tscn").instantiate()
	root.add_child(arena)
	arena.settings.sound = false
	actor = arena.hero
	control = arena.control
	actor.combat.started.connect(func(_name: StringName): attacks+=1)
	actor.combat.impact.connect(func(_p: Vector3,_heavy: bool,_sharp: bool): contacts+=1)
	var started := Time.get_ticks_msec()
	for frame in frames_to_run:
		await physics_frame
		var lap := frame%MAX_CASE_STEPS
		match lap:
			12:
				reset_trial(case_count)
				case_count += 1
			258, 284:
				arena.handle("pause")
				pause_switches += 1
			333: arena.handle("half")
			423: arena.handle("normal")
			552:
				# Exercise a load transfer and recovery while other dummies animate.
				var enemy: SandboxDummy = arena.spawner.enemies[-1]
				enemy.receive_hit(17,Vector3(1.0,.38,4.7),enemy.position+Vector3.UP*1.11,100000+case_count)
		if lap>=40:
			exercise(frame)
		if actor.claws.state!=last_claw_state:
			last_claw_state = actor.claws.state
			claw_changes += 1
		if frame%6==0:
			audit()
		if not failure.is_empty():
			break
		if frame%3600==3599:
			print("Soak ",frame+1," ticks · ",attacks," attacks · ",contacts," impacts · ",claw_changes," blade states")
	if arena.paused:
		arena.handle("pause")
	Engine.time_scale = 1.0
	control.cancel_attack()
	control.pending.clear()
	control.stick = Vector2.ZERO
	control.touch_running = false
	for i in 240:
		await physics_frame
	if failure.is_empty() and (actor.combat.committed() or not actor.claws.stable()):
		failure = "Combat or blades remain locked after inputs stop"
	if failure.is_empty() and (attacks<15 or contacts<1 or active_ragdoll_peak<1 or claw_changes<12):
		failure = "Trial did not exercise enough distinct gameplay"
	print("Soak seed ",seed_used," · ",case_count," populations · ",pause_switches," pause changes · peak ragdolls ",active_ragdoll_peak,
		" · wall time ",snappedf(float(Time.get_ticks_msec()-started)/1000.0,.1)," s")
	if not failure.is_empty():
		push_error(failure)
	quit(0 if failure.is_empty() else 1)
