extends SceneTree

var sandbox: Node3D
var actor: SandboxHero
var controls: SandboxInput
var combat: SandboxCombat
var moves: Array[StringName] = []
var failures: PackedStringArray = []
var damage_events := 0

func _initialize() -> void:
	call_deferred(&"run")

func frames(count: int) -> void:
	for i in count:
		await physics_frame

func check(result: bool, label: String) -> void:
	print(("PASS " if result else "FAIL ")+label)
	if not result:
		failures.append(label)

func restart(sharp := false) -> void:
	sandbox.spawner.clear()
	sandbox.reset_player()
	controls.stick = Vector2.ZERO
	moves.clear()
	await frames(12)
	if sharp:
		controls.push(&"claws")
		await frames(32)

func queue_at(t: float) -> void:
	for i in 62:
		if not combat.active.is_empty() and combat.phase()>=t:
			break
		await frames(1)
	controls.push(&"attack")
	await frames(2)

func try_route(sharp: bool, route: int) -> void:
	await restart(sharp)
	var mode := "claw" if sharp else "unarmed"
	combat.route_index = route
	controls.push(&"attack")
	for n in 2:
		var before := moves.size()
		await queue_at(.42)
		for i in 64:
			await frames(1)
			if moves.size()>before and (n>0 or moves.size()>1):
				break
	await frames(50)
	var expected: Array[StringName] = []
	for name in combat.routes[mode][route]:
		expected.append(StringName(mode+"_"+String(name)))
	check(moves==expected,"%s route %d plays all authored links %s" % [mode,route+1,str(moves)])

func touch(index: int, point: Vector2, pressed: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.position = point
	event.pressed = pressed
	root.push_input(event,true)

func held(sharp: bool) -> void:
	await restart(sharp)
	controls.attack_button(47,true)
	await frames(8)
	var charged_empty := moves.is_empty()
	await frames(9)
	controls.attack_button(47,false)
	await frames(55)
	var heavy := &"claw_heavy_attack" if sharp else &"unarmed_heavy"
	check(charged_empty and moves==[heavy],"hold resolves once to %s" % heavy)

func heavy_contact(sharp: bool) -> void:
	await restart(sharp)
	sandbox.spawner.spawn(1)
	var target: SandboxDummy = sandbox.spawner.enemies[0]
	target.position = actor.position+Vector3(-.06,0,.72)
	await frames(9)
	controls.attack_button(47,true)
	await frames(17)
	controls.attack_button(47,false)
	await frames(45)
	check(target.health<100 and target.ragdoll.running,
		"heavy %s reaches a real hurtbox and leads to a fall" % ("claw" if sharp else "fist"))

func long_route() -> void:
	await restart(true)
	controls.push(&"attack")
	for n in 4:
		var old_id := combat.strike_id
		await queue_at(.39)
		for i in 62:
			await frames(1)
			if combat.strike_id!=old_id and moves.size()>n+1:
				break
	await frames(73)
	check(moves==[&"claw_slash_left",&"claw_slash_right",&"claw_diagonal_left",
		&"claw_reverse_slash",&"claw_spinning_attack"] and not combat.committed(),
		"extended five-move route ends without a stuck combat state")

func draw_on_move(running: bool) -> void:
	await restart()
	controls.stick = Vector2.UP
	controls.touch_running = running
	await frames(48)
	var speed := actor.get_real_velocity().length()
	var phase := actor.graph.gait_phase
	var position := actor.position
	controls.push(&"claws")
	await frames(12)
	check(actor.graph.upper_only and actor.graph.current==&"claws_extend_moving",
		"moving deployment uses an upper-body filter")
	check(actor.get_real_velocity().length()>speed*.96 and actor.position.distance_to(position)>.33
		and actor.graph.gait_phase!=phase,"deployment preserves movement speed and stride phase")
	await frames(28)
	check(actor.claws.state==ClawRig.State.EXTENDED and actor.claws.blades.size()==4,
		"moving deployment finishes with exactly four blades")
	controls.push(&"claws")
	await frames(9)
	check(actor.graph.upper_only and actor.graph.current==&"claws_retract_moving" and
		actor.get_real_velocity().length()>speed*.96,"moving retraction preserves locomotion")
	await frames(25)
	var hidden := true
	for blade in actor.claws.blades:
		hidden = hidden and not blade.visible
	check(actor.claws.state==ClawRig.State.RETRACTED and hidden,"retraction hides all four blade meshes")


func start_stride_during_deployment() -> void:
	await restart()
	controls.stick = Vector2.UP
	controls.push(&"claws")
	await frames(3)
	check(actor.graph.upper_only and actor.graph.current==&"claws_extend_moving",
		"same-frame movement and claws select the upper-body draw")
	await restart()
	controls.push(&"claws")
	await frames(10)
	var time := actor.graph.action_time
	var starts_full_body := not actor.graph.upper_only and actor.graph.current==&"claws_extend_idle"
	controls.stick = Vector2.UP
	await frames(8)
	check(starts_full_body and actor.graph.upper_only and actor.graph.action_time>time and
		actor.graph.current==&"claws_extend_idle","joining a stride preserves the current deployment phase")
	await frames(22)
	check(actor.claws.state==ClawRig.State.EXTENDED and actor.get_real_velocity().length()>1.9,
		"deployment and stride finish without cancelling one another")
	controls.stick = Vector2.ZERO
	await frames(145)
	check(actor.graph.guard_blend<.002 and actor.graph.guard_style>.95,
		"claw guard returns to neutral without blending through fists")


func stride_out_of_a_miss() -> void:
	await restart()
	controls.push(&"attack")
	for i in 45:
		await frames(1)
		if combat.recovering:
			break
	var stationary := actor.graph.current==&"unarmed_missed_attack_recovery" and not actor.graph.upper_only
	controls.stick = Vector2.UP
	await frames(7)
	check(stationary and actor.graph.upper_only and actor.graph.current==&"unarmed_missed_attack_recovery" and
		actor.get_real_velocity().length()>.9,"the arms finish a miss over the returning stride")
	await frames(37)
	check(not combat.committed() and actor.get_real_velocity().length()>2.0,
		"locomotion continues after the layered recovery")


func launch(sharp: bool) -> void:
	await restart(sharp)
	controls.stick = Vector2.UP
	controls.touch_running = true
	await frames(45)
	controls.push(&"attack")
	await frames(3)
	var valid := combat.active_name==(&"claw_running_attack" if sharp else &"unarmed_running_attack")
	var origin := actor.position.z
	await frames(13)
	check(valid and actor.position.z>origin+.35,"running attack carries bounded forward momentum")
	await restart(sharp)
	controls.push(&"jump")
	await frames(15)
	controls.push(&"attack")
	await frames(3)
	var air_name := &"claw_air_attack" if sharp else &"unarmed_air_attack"
	check(combat.active_name==air_name and actor.airborne,"%s selects the airborne move" % air_name)
	for i in 5:
		await frames(3)
		controls.push(&"attack")
	await frames(50)
	check(moves==[air_name] and actor.is_on_floor() and not combat.committed(),
		"air presses launch one attack and landing returns control")

func run() -> void:
	sandbox = load("res://scenes/sandbox/sandbox.tscn").instantiate()
	root.add_child(sandbox)
	sandbox.settings.sound = false
	actor = sandbox.hero
	combat = actor.combat
	controls = sandbox.control
	combat.started.connect(func(clip: StringName): moves.append(clip))
	combat.impact.connect(func(_point: Vector3,_heavy: bool,_sharp: bool): damage_events+=1)
	var valid := true
	for name in combat.attacks:
		var item: Dictionary = combat.attacks[name]
		valid = valid and actor.graph.player.has_animation(name)
		valid = valid and absf(actor.graph.player.get_animation(name).length-float(item.duration))<.010
		for edge in item.links:
			valid = valid and name in combat.attacks[edge].predecessors
	check(valid and combat.attacks.size()==24,"24 imported attacks match timing and reciprocal graph edges")
	for sharp in [false,true]:
		for route in 3:
			await try_route(sharp,route)
		await held(sharp)
		await heavy_contact(sharp)
		await launch(sharp)
	await long_route()
	await draw_on_move(false)
	await draw_on_move(true)
	await start_stride_during_deployment()
	await stride_out_of_a_miss()

	await restart()
	controls.push(&"attack")
	await frames(8)
	controls.push(&"claws")
	for i in 12:
		controls.push(&"attack")
		await frames(2)
	await frames(56)
	check(moves.size()==1 and actor.claws.state==ClawRig.State.EXTENDED and not combat.committed(),
		"mode request clears the queued chain before deploying")

	await restart()
	controls.push(&"attack")
	await queue_at(.32)
	sandbox.handle("pause")
	await frames(18)
	sandbox.handle("pause")
	await frames(55)
	check(moves.size()==1 and not combat.committed(),"pause flushes the buffered strike before resuming")
	await restart(true)
	sandbox.spawner.spawn(2)
	var dummies: Array = sandbox.spawner.enemies
	dummies[0].position = actor.position+Vector3(.34,0,.70)
	dummies[1].position = actor.position+Vector3(-.34,0,.70)
	await frames(12)
	var before := damage_events
	combat.begin(&"claw_double_slash",false)
	await frames(45)
	check(dummies[0].health<100 and dummies[1].health<100 and damage_events==before+2,
		"two-hand sweep hits two different targets once each")
	await restart()
	sandbox.spawner.spawn(1)
	var target: SandboxDummy = sandbox.spawner.enemies[0]
	target.infinite = true
	for i in 4:
		target.receive_hit(8,Vector3(0,0,3.54),target.position+Vector3.UP*.43,700+i,&"Thigh_L")
		await frames(7)
	check(target.state in [SandboxDummy.State.STAGGER,SandboxDummy.State.RAGDOLL],
		"consecutive leg contacts drain balance into a controlled fall")

	await restart()
	var hud: SandboxHUD = sandbox.hud
	var attack: Vector2 = hud.buttons[&"attack"][0]
	touch(5,hud.joy_home+Vector2.UP*55,true)
	touch(12,attack,true)
	await frames(16)
	touch(12,attack,false)
	check(controls.stick.length()>.4 and moves==[&"unarmed_heavy"],
		"touch holds the attack while another pointer controls movement")
	touch(5,hud.joy_home,false)
	await frames(65)
	check(not combat.committed() and controls.attack_pointers.is_empty(),"rapid touch and release leave a clean input state")
	quit(0 if failures.is_empty() else 1)
