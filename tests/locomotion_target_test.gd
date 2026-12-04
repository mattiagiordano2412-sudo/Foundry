extends SceneTree

var failures := 0

func _initialize() -> void:
	call_deferred(&"run")

func frames(count: int) -> void:
	for i in count:
		await physics_frame

func check(result: bool, label: String) -> void:
	print(("PASS " if result else "FAIL ")+label)
	if not result:
		failures += 1

func alignment(hero: SandboxHero, enemy: SandboxDummy) -> float:
	var direction := EnemyNavigation.planar(enemy.global_position-hero.global_position).normalized()
	return hero.global_basis.z.dot(direction)

func run() -> void:
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	await scene_changed
	var arena := current_scene
	arena.settings.sound = false
	var hero: SandboxHero = arena.hero
	var control: SandboxInput = arena.control
	await frames(12)
	for clip in [&"walk_cycle",&"run_cycle",&"bipedal_sprint_loop",&"hero_quadruped_sprint",
			&"bipedal_to_feral_transition",&"feral_jump_takeoff",&"feral_jump_landing"]:
		check(hero.graph.player.has_animation(clip) and hero.graph.player.get_animation(clip).get_track_count()>0,
			"iOS entry scene loads "+String(clip))
	# The entry point can be a cinematic with deliberately disabled input.
	# Exercise free movement in the shipped open-world scene instead.
	change_scene_to_file("res://scenes/island/unhinged.tscn")
	await scene_changed
	arena = current_scene
	arena.settings.sound = false
	hero = arena.hero
	control = arena.control
	control.desktop = false
	await frames(12)
	control.stick = Vector2.UP
	await frames(5)
	check(hero.graph.current==&"walk_start","touch stick starts walk animation")
	control.touch_running = true
	await frames(4)
	check(hero.graph.current==&"run_start","run input replaces the walk start while accelerating")
	control.stick = Vector2.ZERO
	await frames(4)
	check(hero.graph.current==&"run_stop","short run switches to the stop animation")
	control.stick = Vector2.UP
	await frames(4)
	check(hero.graph.current==&"run_start","new input interrupts the stop animation")

	change_scene_to_file("res://scenes/sandbox/sandbox.tscn")
	await scene_changed
	arena = current_scene
	arena.settings.sound = false
	hero = arena.hero
	control = arena.control
	await frames(12)
	var start := hero.position
	control.stick = Vector2.UP
	control.push(&"attack")
	await frames(10)
	check(hero.combat.active_name==&"unarmed_jab_left" and hero.graph.upper_only and hero.position.z-start.z>.13,
		"walk forward during the jab with the foot animation active")
	var before_retreat := hero.position
	control.stick = Vector2.DOWN
	await frames(7)
	check(hero.combat.committed() and hero.graph.direction_mix>.30 and hero.velocity.z<-.5
		and hero.position.z<before_retreat.z+.04,
		"reverse direction during the strike with backward steps")
	arena.reset_player()
	control.stick = Vector2.ZERO
	await frames(12)
	var heavy_start := hero.global_position
	var ankle := hero.ankles[0]
	var foot_start := hero.graph.skeleton.get_bone_global_pose(ankle).origin
	control.stick = Vector2.UP
	control.push(&"heavy")
	await frames(13)
	var foot_now := hero.graph.skeleton.get_bone_global_pose(ankle).origin
	check(hero.combat.active_name==&"unarmed_heavy" and hero.graph.upper_only and hero.global_position.distance_to(heavy_start)>.12 and foot_now.distance_to(foot_start)>.025,
		"moving heavy attack advances the legs and the character together")
	arena.reset_player()
	control.stick = Vector2.ZERO
	await frames(12)
	var kick_start := hero.global_position
	control.stick = Vector2.UP
	hero.combat.begin(&"unarmed_kick",false,Vector3.FORWARD)
	await frames(6)
	check(hero.graph.upper_only and hero.global_position.distance_to(kick_start)>.025,"kick wind-up permits an actual step")
	for i in 55:
		if hero.combat.phase()>=.39:
			break
		await frames(1)
	check(hero.combat.active_name==&"unarmed_kick" and not hero.graph.upper_only,"kick restores the full leg animation at impact")
	arena.reset_player()
	control.stick = Vector2.ZERO
	await frames(12)
	var training: EnemyProfile = arena.intelligence.profiles[&"training"]
	arena.spawner.spawn_at(hero.global_position+Vector3(.88,0,-.46),Vector3.FORWARD,training,&"neutral")
	var enemy: SandboxDummy = arena.spawner.enemies.back()
	enemy.infinite = true
	await frames(3)
	control.push(&"heavy")
	await frames(4)
	check(hero.combat.assisted_target==enemy and hero.global_basis.z.x>.5,"attack turns toward a nearby target behind the shoulder")
	for i in 30:
		if hero.combat.phase()>=.42:
			break
		await frames(1)
	check(alignment(hero,enemy)>.98,"body faces its target through the contact window")
	var old_heading := hero.rotation.y
	enemy.position = hero.position+Vector3(.94,0,.49)
	await frames(9)
	check(hero.combat.assisted_target==enemy and alignment(hero,enemy)>.98 and absf(angle_difference(old_heading,hero.rotation.y))>.25,
		"body tracks a moving target past the old wind-up limit")
	await frames(65)
	check(hero.combat.assisted_target==null,"attack recovery releases the target")
	control.push(&"focus_ability")
	await frames(4)
	check(is_equal_approx(arena.intelligence.actor_time_scale,.40),"Focus slows NPC movement and AI to 40 percent speed")
	arena.abilities.focus_charge = .001
	await frames(4)
	check(not arena.abilities.focus_active and is_equal_approx(arena.intelligence.actor_time_scale,1.0),
		"NPCs return to full speed when Focus ends")

	arena.spawner.clear()
	arena.reset_player()
	control.stick = Vector2.ZERO
	await frames(12)
	control.push(&"heavy")
	await frames(4)
	check(not hero.combat.active.is_empty(),"heavy starts before interruption")
	hero.graph.clear()
	var before_unlock := hero.global_position
	control.stick = Vector2.UP
	await frames(18)
	check(hero.combat.active.is_empty() and not hero.combat.committed() and hero.global_position.distance_to(before_unlock)>.15,
		"interrupted attack releases movement without a reset")

	arena.hud.release_all()
	var pointer := InputEventScreenTouch.new()
	pointer.index = 3
	pointer.pressed = true
	pointer.position = arena.hud.joy_home-Vector2(0,51)
	arena.hud._input(pointer)
	check(arena.hud.joy_id==3 and control.stick.length()>.3,"touch joystick is held before cancellation")
	var cancelled := InputEventScreenTouch.new()
	cancelled.index = 3
	cancelled.pressed = true
	cancelled.canceled = true
	cancelled.position = pointer.position
	arena.hud._input(cancelled)
	pointer.index = 4
	arena.hud._input(pointer)
	check(arena.hud.joy_id==4 and control.stick.length()>.3,"touch joystick recovers after a canceled finger")
	arena.hud.release_all()

	arena.spawner.clear()
	arena.reset_player()
	hero.position = Vector3(0,.035,-20)
	await frames(12)
	control.stick = Vector2.UP
	control.touch_running = true
	await frames(140)
	var short_ticks := 0
	var short_contacts := 0
	var long_contacts := 0
	var previous_long := hero.graph.feral_long_bound
	var changes := 0
	for i in 100:
		await frames(1)
		var long_bound := hero.graph.feral_long_bound
		var hand_contact := hero.hand_planted.has(true)
		changes += int(long_bound!=previous_long)
		previous_long = long_bound
		if long_bound:
			long_contacts += int(hand_contact)
		else:
			short_ticks += 1
			short_contacts += int(hand_contact)
	check(hero.quad_active and changes>=3 and short_ticks>15,
		"full touch sprint alternates short and long bounds")
	check(short_contacts==0 and long_contacts>0,
		"only the longer feral bound uses the hand plant")
	quit(0 if failures==0 else 1)
