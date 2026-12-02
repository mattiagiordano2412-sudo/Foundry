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

func mixed_routes(sharp: bool) -> void:
	for pattern in ["LLLL","LLH","LHL","HLL","LLLH","HH","LHH","HLH"]:
		await restart(sharp)
		for i in pattern.length():
			if i>0:
				for tick in 45:
					if not combat.active.is_empty() and combat.phase()>=.42:
						break
					await frames(1)
			controls.push(&"heavy" if pattern[i]=="H" else &"attack")
			for tick in 54:
				await frames(1)
				if moves.size()>i:
					break
		var result := ""
		for name in moves:
			result += "H" if combat.attacks[name].get("intent","light")=="heavy" else "L"
		check(result==pattern,"%s branches %s (%s)" % ["claws" if sharp else "unarmed",pattern,result])

func feral_strikes(sharp: bool) -> void:
	for heavy in [false,true]:
		await restart(sharp)
		actor.position = Vector3(0,.035,-20)
		controls.stick = Vector2.UP
		controls.touch_running = true
		await frames(154)
		var running := actor.quad_active and actor.get_real_velocity().length()>9.5
		controls.push(&"heavy" if heavy else &"attack")
		await frames(3)
		var expected := ("claw" if sharp else "unarmed")+("_sprint_heavy" if heavy else "_sprint_attack")
		check(running and combat.active_name==StringName(expected) and actor.get_real_velocity().length()>8.3,
			"%s starts directly at feral speed" % expected)

func draw_on_move(running: bool) -> void:
	await restart()
	controls.stick = Vector2.UP
	controls.touch_running = running
	await frames(48)
	var speed := actor.tuning.run_speed if running else actor.get_real_velocity().length()
	var phase := actor.graph.gait_phase
	var position := actor.position
	controls.push(&"claws")
	await frames(12)
	check(actor.graph.upper_only and actor.graph.current==&"claws_extend_moving",
		"moving deployment uses an upper-body filter")
	check(actor.get_real_velocity().length()>speed*.96 and actor.position.distance_to(position)>.33
		and actor.graph.gait_phase!=phase,"deployment preserves movement speed and stride phase")
	var seated := true
	var reveal_samples := 0
	for i in 28:
		await frames(1)
		if actor.claws.fraction>.06 and actor.claws.fraction<.94:
			reveal_samples += 1
			var rig := actor.claws.skeleton
			for blade_index in 4:
				var socket := rig.to_global(rig.get_bone_global_pose(actor.claws.bones[blade_index]).origin)
				seated = seated and socket.distance_to(actor.claws.strike_point(blade_index,0.0))<.003
	check(seated and reveal_samples>2,"all four emerging centerlines stay seated in their animated sockets")
	check(actor.claws.state==ClawRig.State.EXTENDED and actor.claws.blades.size()==4,
		"moving deployment finishes with exactly four blades")
	var paired := true
	for i in [0,2]:
		var start := actor.claws.strike_point(i,0.0)
		var tip := actor.claws.strike_point(i,1.0)
		var other_start := actor.claws.strike_point(i+1,0.0)
		var other_tip := actor.claws.strike_point(i+1,1.0)
		paired = paired and absf(start.distance_to(other_start)-.042)<.006 and tip.distance_to(start)>.22
		paired = paired and (tip-start).angle_to(other_tip-other_start)<.018
	check(paired,"the two visible blades on each wrist keep parallel axes and socket spacing")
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
	check(absf(actor.graph.guard_blend-.35)<.02 and actor.graph.guard_style>.95,
		"claw guard settles into a blade-safe relaxed stance without blending through fists")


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

func audit_attack_pose() -> void:
	actor.set_physics_process(false)
	actor.graph.tree.active = false
	var player := actor.graph.player
	var rig := actor.graph.skeleton
	var root_bone := rig.find_bone(&"Root")
	var joint_names := ["Forearm_","Hand_","Claw1_","Claw2_"]
	var fists_max := 0.0
	var claws_max := 0.0
	var invalid_axes := PackedStringArray()
	for clip in combat.attacks:
		var data: Dictionary = combat.attacks[clip]
		player.play(clip,0.0)
		for i in 61:
			var phase := i/60.0
			player.seek(phase*player.current_animation_length,true)
			for window in data.impacts:
				if phase<float(window[1]) or phase>float(window[2]):
					continue
				for side in range(2) if window[0]==2 else [int(window[0])]:
					var suffix := "L" if side==0 else "R"
					var pose: Array[Transform3D] = []
					for name: String in joint_names:
						pose.append(rig.get_bone_global_pose(rig.find_bone(name+suffix)))
					var forearm := pose[1].origin-pose[0].origin
					var wrist := rad_to_deg(forearm.angle_to(pose[1].basis.y))
					if data.mode!="claw":
						fists_max = maxf(fists_max,wrist)
						continue
					claws_max = maxf(claws_max,wrist)
					var midpoint := (float(window[1])+float(window[2]))*.5
					if absf(phase-midpoint)>.010:
						continue
					var root_inverse := rig.get_bone_global_pose(root_bone).basis.inverse()
					for blade: Transform3D in [pose[2],pose[3]]:
						var axis := (root_inverse*blade.basis*Vector3(0,ClawRig.BLADE_LENGTH,ClawRig.BLADE_CURVE)).normalized()
						var outward := axis.x*(1 if side==0 else -1)
						var intended := outward>.80 if data.style=="spin" else axis.z>.65
						if data.style=="diagonal" or data.style=="dive":
							intended = intended and axis.y<-.12
						if data.style=="reverse":
							intended = intended and outward>.19
						if not intended and not clip in invalid_axes:
							invalid_axes.append(clip)
	check(fists_max<25.0 and claws_max<34.0,
		"loaded forearms and wrists stay aligned (max %.1f° fists, %.1f° claws)" % [fists_max,claws_max])
	check(invalid_axes.is_empty(),"both blade axes follow the direction of their active strike %s" % [invalid_axes])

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
	check(valid and combat.attacks.size()==36,"36 imported attacks match timing and reciprocal graph edges")
	for sharp in [false,true]:
		for route in 3:
			await try_route(sharp,route)
		await held(sharp)
		await heavy_contact(sharp)
		await launch(sharp)
		await feral_strikes(sharp)
		await mixed_routes(sharp)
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
	var attack: Vector2 = hud.buttons[&"heavy"][0]
	touch(5,hud.joy_home+Vector2.UP*55,true)
	touch(12,attack,true)
	await frames(16)
	touch(12,attack,false)
	check(controls.stick.length()>.4 and moves==[&"unarmed_heavy"],
		"dedicated heavy touch responds while another pointer controls movement")
	touch(5,hud.joy_home,false)
	await frames(65)
	check(not combat.committed() and controls.attack_pointers.is_empty(),"rapid touch and release leave a clean input state")
	audit_attack_pose()
	quit(0 if failures.is_empty() else 1)
