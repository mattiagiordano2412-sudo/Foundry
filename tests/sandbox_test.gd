extends SceneTree

var sandbox: Node3D
var hero: SandboxHero
var controls: SandboxInput
var spawner: DummySpawner
var failures := PackedStringArray()
var hits := 0
var blocked_hits := 0
var ground_steps := 0

func _initialize() -> void:
	call_deferred(&"run")

func frames(number: int) -> void:
	for i in number:
		await physics_frame

func expect(value: bool, message: String) -> void:
	if not value:
		failures.append(message)
	print(("PASS " if value else "FAIL ") + message)

func settle() -> void:
	controls.stick = Vector2.ZERO
	await frames(24)

func move(dir: Vector2, ticks: int, run_mode := false) -> float:
	var origin := hero.global_position
	controls.stick = dir
	controls.touch_running = run_mode
	await frames(ticks)
	controls.stick = Vector2.ZERO
	controls.touch_running = false
	var displacement := origin.distance_to(hero.global_position)
	await frames(16)
	return displacement

func evaluate_gait(running: bool) -> float:
	sandbox.reset_player()
	var sprint_enabled := hero.tuning.auto_quad
	hero.tuning.auto_quad = false
	await frames(9)
	controls.stick = Vector2.UP
	controls.touch_running = running
	await frames(40)
	var rig := hero.graph.skeleton
	var hip := rig.find_bone(&"Pelvis")
	var feet := [rig.find_bone(&"Foot_L"),rig.find_bone(&"Foot_R")]
	var knees := [rig.find_bone(&"Shin_L"),rig.find_bone(&"Shin_R")]
	var thighs := [rig.find_bone(&"Thigh_L"),rig.find_bone(&"Thigh_R")]
	var support_angles: Array[float] = []
	var lowest := Vector2(INF,INF)
	var highest := Vector2(-INF,-INF)
	var pelvis_range := Vector2(INF,-INF)
	var old := [Vector3.ZERO,Vector3.ZERO]
	var old_support := [false,false]
	var drift := 0.0
	var samples := 0
	var contacts_before := ground_steps
	for i in 64:
		await frames(1)
		var pelvis := rig.get_bone_global_pose(hip).origin.y
		pelvis_range.x = minf(pelvis_range.x,pelvis)
		pelvis_range.y = maxf(pelvis_range.y,pelvis)
		for foot in 2:
			var local := rig.get_bone_global_pose(feet[foot]).origin
			lowest[foot] = minf(lowest[foot],local.y)
			highest[foot] = maxf(highest[foot],local.y)
			var world := rig.to_global(local)
			var old_point: Vector3 = old[foot]
			var portion := fposmod(hero.graph.gait_phase+foot*.5,1.0)/(.43 if running else .56)
			var support := portion>.17 and portion<.68
			if not running and portion>.32 and portion<.68:
				var knee := rig.get_bone_global_pose(knees[foot]).origin
				var thigh := rig.get_bone_global_pose(thighs[foot]).origin
				support_angles.append(rad_to_deg((thigh-knee).angle_to(local-knee)))
			if support and old_support[foot]:
				drift += Vector2(world.x-old_point.x,world.z-old_point.z).length()*60.0
				samples += 1
			old_support[foot] = support
			old[foot] = world
	controls.touch_running = false
	hero.tuning.auto_quad = sprint_enabled
	await settle()
	var label := "run" if running else "walk"
	var amplitude := highest-lowest
	expect(amplitude.x > .085 and amplitude.y > .085,"%s bends and lifts both legs in the rendered pose" % label)
	var mean_drift := drift/maxi(1,samples)
	expect(samples > 15 and mean_drift<.48,"%s stays planted in mid-stance (%.3f m/s)" % [label,mean_drift])
	expect(ground_steps-contacts_before >= 2,"%s emits repeated grounded contacts" % label)
	if not support_angles.is_empty():
		support_angles.sort()
		var middle := support_angles[support_angles.size()/2]
		expect(middle>140.0 and middle<173.0,"support knee remains extended and unlocked (%.1f° median)" % middle)
	return pelvis_range.y-pelvis_range.x

func touch(index: int, position: Vector2, pressed: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.position = position
	event.pressed = pressed
	root.push_input(event,true)

func drag(index: int, position: Vector2, relative: Vector2) -> void:
	var event := InputEventScreenDrag.new()
	event.index = index
	event.position = position
	event.relative = relative
	root.push_input(event,true)

func run() -> void:
	sandbox = load("res://scenes/sandbox/sandbox.tscn").instantiate()
	root.add_child(sandbox)
	sandbox.settings.sound = false
	hero = sandbox.hero
	controls = sandbox.control
	spawner = sandbox.spawner
	hero.stepped.connect(func(_point: Vector3,_load: float): ground_steps += 1)
	hero.combat.impact.connect(func(_point: Vector3,_heavy: bool,_sharp: bool): hits += 1)
	hero.combat.wall_contact.connect(func(_point: Vector3,_sharp: bool): blocked_hits += 1)
	await frames(24)
	expect(hero.is_on_floor(),"sandbox startup and grounded hero")
	expect(hero.graph.skeleton.get_bone_count() >= 25,"complete imported skeleton")
	expect(hero.graph.player.get_animation_list().size() >= 48,"48 authored clips imported")
	spawner.clear()
	expect(hero.graph.player.has_animation(&"walk_cycle") and hero.graph.player.has_animation(&"run_cycle"),
		"import preserves the two AnimationTree gait names")
	var walk_bounce := await evaluate_gait(false)
	var run_bounce := await evaluate_gait(true)
	expect(run_bounce > walk_bounce+.024,"run adds a distinct push-off and pelvis rebound")
	for i in 4:
		sandbox.reset_player()
		await frames(5)
		var heading := [Vector2.UP,Vector2.DOWN,Vector2.LEFT,Vector2.RIGHT][i] as Vector2
		expect(await move(heading,30)>0.68,"movement in camera direction %s" % heading)
	sandbox.reset_player()
	await frames(10)
	var walk := await move(Vector2.UP,43)
	sandbox.reset_player()
	await frames(10)
	var run_distance := await move(Vector2.UP,43,true)
	expect(run_distance>walk*1.50,"accelerated run exceeds walk (%0.2f m vs %0.2f m)" % [run_distance,walk])
	await settle()
	expect(Vector2(hero.velocity.x,hero.velocity.z).length() < 0.02,"controller brakes to a stop")
	controls.stick = Vector2.UP
	await frames(20)
	controls.stick = Vector2.DOWN
	await frames(34)
	expect(hero.global_basis.z.z < -0.75,"rapid reversal turns the avatar")
	await settle()
	sandbox.reset_player()
	await frames(12)
	for i in 3:
		controls.push(&"jump")
		var highest := 0.0
		for j in 54:
			await frames(1)
			highest = maxf(highest,hero.global_position.y)
			if j==18:
				controls.push(&"jump")
		expect(highest > 0.61 and highest < .94 and hero.is_on_floor(),"jump %d, no midair retrigger (%.2f m)" % [i+1,highest])
	sandbox.reset_player()
	controls.stick = Vector2.UP
	controls.touch_running = true
	await frames(40)
	controls.push(&"jump")
	var landed_full_body := false
	var landed_into_stride := false
	for i in 64:
		await physics_frame
		if String(hero.graph.current).begins_with("jump_land_"):
			landed_full_body = landed_full_body or not hero.graph.upper_only
			landed_into_stride = landed_into_stride or hero.graph.upper_only
	expect(landed_full_body and landed_into_stride and hero.get_real_velocity().length()>4.2,
		"running jump absorbs the landing before reopening the stride")
	await settle()
	hero.position = Vector3(-8.1,.035,6.45)
	await frames(11)
	await move(Vector2.UP,60,true)
	expect(hero.global_position.z < 7.30,"wall clips controller movement")
	hero.position = Vector3(-8.1,.035,8.05)
	sandbox.camera.global_position = hero.position + Vector3.UP*1.13
	await frames(7)
	expect(sandbox.camera.actual_distance < .8,"camera retracts on a wall behind the hero")
	hero.position.y = -4
	await frames(4)
	expect(hero.position.distance_to(sandbox.HOME) < .10,"falling outside the arena resets the hero")
	hero.position = Vector3(-10.5,.036,-3.24)
	await frames(9)
	controls.stick = Vector2.UP
	var ramp_tilt := 0.0
	for i in 126:
		await physics_frame
		for tilt in hero.graph.pose.foot_tilts:
			ramp_tilt = maxf(ramp_tilt,tilt.get_angle())
	expect(hero.position.y > 1.10 and hero.position.z > 0.6,"slope and ramp seam allow access to the platform")
	expect(ramp_tilt>deg_to_rad(3.0) and ramp_tilt<=deg_to_rad(14.1),
		"planted foot adapts gently to the ramp (%.1f°)" % rad_to_deg(ramp_tilt))
	await settle()
	sandbox.reset_player()
	await frames(10)
	controls.push(&"attack")
	await frames(45)
	expect(hits==0,"punch in open air does not produce damage")
	var target_count := spawner.spawn(1)
	expect(target_count==1 and spawner.enemies.size()==1,"single valid dummy spawn")
	var target := spawner.enemies[0]
	target.position = hero.position + Vector3(.10,0,.70)
	await frames(12)
	controls.push(&"attack")
	await frames(43)
	expect(target.health < 100 and hits==1,"animated fist contacts nearby hurtbox once (HP %.0f)" % target.health)

	spawner.clear()
	sandbox.reset_player()
	var block_position := hero.position+Vector3(0,.82,.39)
	sandbox.block("Test-only barrier",block_position,Vector3(1.4,1.8,.13))
	spawner.spawn(1)
	target = spawner.enemies[0]
	target.position = hero.position + Vector3(.10,0,.91)
	await frames(9)
	var previous_hits := hits
	controls.push(&"attack")
	await frames(45)
	expect(blocked_hits > 0 and hits == previous_hits and target.health == 100,
		"animated fist hits the wall and cannot damage a target behind it")
	sandbox.stage.get_node("Test-only barrier").queue_free()
	spawner.clear()
	sandbox.reset_player()
	await frames(6)
	controls.push(&"attack")
	await frames(10)
	var first_id := hero.combat.strike_id
	var first_clip: StringName = hero.graph.current
	controls.push(&"attack")
	await frames(26)
	expect(hero.combat.strike_id == first_id+1 and first_clip == &"unarmed_jab_left",
		"late input buffers next alternating punch while the current clip finishes")
	await frames(34)
	for i in 100:
		controls.push(&"claws")
		await frames(30)
		if hero.claws.state != ClawRig.State.EXTENDED or hero.claws.fraction < .999:
			failures.append("extension iteration %d" % i)
		controls.push(&"claws")
		await frames(30)
		if hero.claws.state != ClawRig.State.RETRACTED or hero.claws.fraction > .001:
			failures.append("retraction iteration %d" % i)
	expect(not str(failures).contains("iteration"),"100 complete extension/retraction loops")
	controls.push(&"claws")
	await frames(14)
	expect(hero.claws.state == ClawRig.State.EXTENDING and hero.claws.fraction > 0 and hero.claws.fraction < 1,
		"progressive visible extension has a bounded intermediate state")
	controls.push(&"claws")
	await frames(55)
	expect(hero.claws.state == ClawRig.State.RETRACTED,"rapid reversal settles in the requested stable state")
	controls.push(&"claws")
	await frames(32)
	spawner.spawn(1)
	target = spawner.enemies[0]
	target.position = hero.position + Vector3(.11,0,.78)
	await frames(10)
	var before := hits
	controls.push(&"attack")
	await frames(9)
	controls.push(&"claws")
	await frames(11)
	expect(hero.claws.state == ClawRig.State.EXTENDED and hero.combat.sharp,"toggle waits behind an active claw attack")
	await frames(51)
	expect(target.health < 100 and hits==before+1,"swept claws contact once per target and attack (HP %.0f)" % target.health)
	expect(hero.claws.state == ClawRig.State.RETRACTED,"deferred toggle retracts after attack recovery")

	target.restore()
	target.infinite = true
	target.can_recover = false
	target.position = Vector3(3,.035,4)
	await frames(14)
	target.receive_hit(90,Vector3(.4,.2,4.7),target.position+Vector3.UP*1.24,9001)
	await frames(22)
	expect(target.ragdoll.running and target.ragdoll.bodies.size()==15,"heavy impact starts 15 articulated physical bones")
	if target.ragdoll.running:
		var hip := target.ragdoll.bodies[0]
		expect(hip.global_position.is_finite() and hip.linear_velocity.length()<7.2,"ragdoll velocities remain bounded")
	if target.ragdoll.running:
		var grouped := true
		var root_position := target.ragdoll.bodies[0].position
		for part in target.ragdoll.bodies:
			if not part.position.is_finite() or part.position.distance_to(root_position)>1.40:
				grouped = false
		expect(grouped,"all ragdoll joints remain with the body")
	await frames(145)
	if target.ragdoll.running:
		var physical_pose := target.ragdoll.bone_world()
		var rig := target.graph.skeleton
		target.try_stand()
		var pose_matches := not target.ragdoll.running
		for joint in [&"Pelvis",&"Head",&"Hand_L",&"Foot_R"]:
			var index := rig.find_bone(joint)
			var current := rig.global_transform*rig.get_bone_global_pose(index)
			pose_matches = pose_matches and current.origin.distance_to(physical_pose[index].origin)<.025
		expect(pose_matches,"first animated recovery frame matches the sampled world-space ragdoll")
	else:
		expect(false,"first animated recovery frame matches the sampled world-space ragdoll")
	target.can_recover = true
	await frames(85)
	expect(not target.ragdoll.running and target.state == SandboxDummy.State.IDLE,"ragdoll settles, aligns and recovers")
	var near_wall := target.stand_location(Vector3(-8.10,.32,7.27),Vector3.FORWARD)
	expect(near_wall.is_finite() and near_wall.z<7.10 and near_wall.distance_to(Vector3(-8.10,.014,7.27))<.42,
		"ragdoll recovery can fit the standing capsule beside an obstacle with a small shift")
	spawner.clear()
	sandbox.reset_player()
	await frames(12)
	var total := spawner.spawn(20)
	total += spawner.spawn(20)
	await frames(160)
	expect(total==sandbox.settings.max_enemies and spawner.enemies.size()==total,"spawn cap and scene stability with %d dummies" % total)
	var separated := true
	for i in spawner.enemies.size():
		for j in range(i+1,spawner.enemies.size()):
			if spawner.enemies[i].position.distance_to(spawner.enemies[j].position)<0.57:
				separated = false
	expect(separated,"spawn positions remain separated")
	var ram: SandboxDummy = spawner.enemies[0]
	var stop: SandboxDummy = spawner.enemies[1]
	ram.position = Vector3(15,.035,0)
	stop.position = Vector3(15,.035,.68)
	await frames(10)
	ram.velocity.z = 3.8
	await frames(28)
	expect(ram.position.distance_to(stop.position) > .53 and ram.position.z < stop.position.z,
		"passive dummies collide while displaced")
	for i in 10:
		var dummy := spawner.enemies[i]
		dummy.infinite = true
		dummy.receive_hit(19,Vector3(0,.18,4.6),dummy.position+Vector3.UP*1.16,9200+i)
	await frames(32)
	var parallel := 0
	var bounded := true
	for dummy in spawner.enemies:
		if dummy.ragdoll.running:
			parallel += 1
			for part in dummy.ragdoll.bodies:
				bounded = bounded and part.global_position.is_finite() and part.linear_velocity.length()<7.2
	expect(parallel==10 and bounded,"150 simultaneous physical bones remain bounded with 36 dummies")
	await frames(210)
	expect(hero.global_position.is_finite() and spawner.enemies.size()==total,"crowded scene remains stable after ragdoll settling")
	sandbox.handle("reset")
	await frames(8)
	expect(spawner.enemies.is_empty() and hero.global_position.distance_to(sandbox.HOME)<0.07,"sandbox reset removes enemies and resets hero")

	var hud: SandboxHUD = sandbox.hud
	var start := hero.position
	var yaw: float = sandbox.camera.yaw
	touch(4,hud.joy_home,true)
	drag(4,hud.joy_home+Vector2.UP*55,Vector2.UP*55)
	touch(9,Vector2(700,300),true)
	drag(9,Vector2(725,300),Vector2(25,0))
	await frames(14)
	touch(9,Vector2(725,300),false)
	expect(controls.stick.length()>0.5 and hero.position.distance_to(start)>.12 and absf(sandbox.camera.yaw-yaw)>.05,
		"independent multitouch IDs for walk and orbit")
	var jump_button: Vector2 = hud.buttons[&"jump"][0]
	touch(12,jump_button,true)
	touch(12,jump_button,false)
	await frames(21)
	expect(hero.position.y > .40 and controls.stick.length() > .5,"third touch can jump during ongoing movement")
	touch(4,hud.joy_home,false)
	expect(controls.stick == Vector2.ZERO,"joystick release clears its own input")
	sandbox.handle("pause")
	var frozen := hero.position
	await frames(24)
	expect(paused and hero.position==frozen,"pause freezes gameplay")
	sandbox.handle("pause")
	await frames(18)
	expect(not paused and hero.position!=frozen,"resume unfreezes physics")
	print("Fidelity smoke failures: ", failures)
	quit(0 if failures.is_empty() else 1)
