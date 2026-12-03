extends SceneTree

var arena: Node3D
var actor: SandboxHero
var world: EnemyWorld
var fails: PackedStringArray = []
var passes := 0

func _initialize() -> void:
	call_deferred(&"run")

func frames(count: int) -> void:
	for i in count:
		await physics_frame

func expect(active: bool, subject: String) -> void:
	print(("PASS " if active else "FAIL ")+subject)
	if active:
		passes += 1
	else:
		fails.append(subject)

func renew() -> void:
	arena.handle("reset")
	world.enabled = true
	world.difficulty = 2
	world.fear_enabled = true
	world.weapons_enabled = true
	world.attacks_enabled = true
	world.navigation_only = false
	await frames(9)

func npc(key: StringName, relative: Vector3, team: StringName = &"hostile") -> SandboxDummy:
	if arena.spawner.spawn(1,key,team)==0:
		push_error("spawn failed for "+String(key))
		return null
	var subject: SandboxDummy = arena.spawner.enemies[-1]
	subject.position = actor.position+relative
	subject.rotation.y = PI
	return subject

func archetypes() -> void:
	for key in [&"brawler",&"brute",&"runner",&"guard"]:
		await renew()
		var subject := npc(key,Vector3(.09,0,3.8))
		var animations := {}
		for i in 445:
			await physics_frame
			if subject.brain.combat.action==&"attack":
				animations[subject.brain.combat.clip] = true
		var dedicated := true
		if key==&"brute":
			dedicated = animations.has(&"npc_brute_smash")
		elif key==&"runner":
			dedicated = animations.has(&"npc_runner_strike")
		expect(subject.brain.combat.count>=2 and actor.health<100.0 and dedicated,
			"%s approaches and scores animated melee contact (%d distinct clips)" % [key,animations.size()])
	await renew()
	var patrol := npc(&"guard",Vector3(3.0,0,5.4),&"guard")
	var origin := patrol.position
	await frames(175)
	expect(patrol.position.distance_to(origin)>.85 and patrol.brain.state==&"patrol","neutral guard patrols without attacking the player")
	var neutral := npc(&"training",Vector3(-3.0,0,4))
	origin = neutral.position
	await frames(120)
	expect(neutral.brain==null and neutral.position.distance_to(origin)<.12,"training dummy remains passive")

func ranged() -> void:
	for key in [&"gunner",&"guard_armed"]:
		await renew()
		var subject := npc(key,Vector3(.03,0,4.1))
		var weapon := subject.brain.combat.weapon
		var shot_angles: Array[float] = []
		var measure := func(origin: Vector3,end: Vector3,_contact: bool):
			shot_angles.append(weapon.weapon.global_basis.z.angle_to(end-origin))
		world.fired.connect(measure)
		for i in 650:
			await physics_frame
			if subject.brain.combat.weapon.reloads>0:
				break
		world.fired.disconnect(measure)
		expect(weapon.drawn and weapon.shots>=weapon.profile.magazine and weapon.reloads>=1 and actor.health<100,
			"%s draws, aims, fires and reloads a bounded magazine" % key)
		expect(not shot_angles.is_empty() and shot_angles.max()<.14,
			"%s barrel follows the emitted pulse before recoil" % key)
	await renew()
	var gunner := npc(&"gunner",Vector3(.04,0,5.0))
	var action_seen := false
	for i in 300:
		await physics_frame
		if gunner.brain.combat.action==&"fire":
			action_seen = true
			break
	var fired := gunner.brain.combat.weapon.shots
	gunner.receive_hit(8,Vector3(.22,.2,5.08),gunner.global_position+Vector3.UP*1.1,world.next_event(),&"Chest",&"claw",actor)
	await frames(72)
	expect(action_seen and gunner.ragdoll.running and gunner.brain.combat.weapon.shots==fired and
		gunner.brain.combat.weapon.lost and world.dropped.size()==1,"knockdown interrupts a pending shot and drops one weapon")
	await frames(300)
	expect(gunner.state==SandboxDummy.State.IDLE and not gunner.ragdoll.running,"armed NPC recovers from its physical pose")
	await renew()
	var heavy := npc(&"brute",Vector3(.05,0,2.1),&"neutral")
	heavy.receive_hit(8,Vector3(1,.2,6.8),heavy.global_position+Vector3.UP*1.35,
		world.next_event(),&"Chest",&"fist",actor)
	await frames(53)
	var safe := heavy.ragdoll.running
	for body in heavy.ragdoll.bodies:
		safe = safe and body.global_position.is_finite() and body.linear_velocity.length()<8.1
	expect(safe and heavy.ragdoll.bodies[0].mass>10.0,"brute uses heavier bounded articulated bodies")


func defense() -> void:
	await renew()
	var guard := npc(&"guard",Vector3(0,0,.95))
	await frames(9)
	guard.brain.combat.cancel()
	var raised := guard.brain.combat.start(&"defend",actor,2)
	guard.brain.combat.elapsed = guard.brain.combat.duration*.43
	var before := guard.health
	guard.receive_hit(20,Vector3(0,.1,3.8),guard.position+Vector3.UP*1.10,
		world.next_event(),&"Chest",&"fist",actor)
	expect(raised and guard.condition.last.kind==&"blocked" and is_equal_approx(before-guard.health,6.0),
		"guard block reduces contact only during its defensive window")
	await renew()
	var runner := npc(&"runner",Vector3(0,0,1.1))
	runner.brain.combat.cooldown = 2.3
	await frames(43)
	actor.combat.begin(&"unarmed_heavy",false)
	var dodged := false
	for i in 45:
		await physics_frame
		dodged = dodged or runner.brain.combat.action==&"dodge"
	expect(dodged,"runner dodges a perceived attack wind-up on Normal")

func occlusion_and_noise() -> void:
	await renew()
	var subject := npc(&"brawler",Vector3(0,0,4.0))
	world.attacks_enabled = false
	await frames(120)
	expect(subject.brain.memory.visible,"visual recognition occurs after a delay")
	var prior := subject.brain.memory.last_position
	actor.position = Vector3(-8.1,.03,8.52)
	subject.position = Vector3(-8.1,.03,6.0)
	subject.rotation.y = 0.0
	subject.brain.facing = Vector3.BACK
	await frames(14)
	expect(not subject.brain.memory.visible and subject.brain.memory.last_position.distance_to(prior)<.20,
		"solid obstacle blocks perception and last known position stays at last sighting")
	var detour := world.route(Vector3(-8.1,.03,6.0),Vector3(-8.1,.03,9.0))
	expect(world.navigation_ready and detour.size()>2,"NavMesh provides a detour around the test wall")
	await renew()
	var patrol := npc(&"guard",Vector3(0,0,3.8),&"guard")
	patrol.position = Vector3(-8.1,.03,6.0)
	patrol.rotation.y = 0.0
	patrol.brain.facing = Vector3.BACK
	patrol.brain.patrol_points = PackedVector3Array([Vector3(-8.1,.03,8.85)])
	var cleared_edge := false
	for i in 650:
		await physics_frame
		cleared_edge = cleared_edge or patrol.position.x>-4.18 or patrol.position.x<-12.1
	expect(cleared_edge and patrol.position.z>8.34 and patrol.position.is_finite(),
		"guard patrol walks around the wall using its collision hull")
	await renew()
	subject = npc(&"guard",Vector3(0,0,6.0),&"neutral")
	subject.brain.profile.patrol = false
	var clue := subject.position+Vector3(1.7,0,1.3)
	world.sound(&"shot",clue,8.0,actor)
	await frames(37)
	expect(subject.brain.memory.heard_kind==&"shot" and not subject.brain.memory.visible and
		subject.brain.memory.heard_position.distance_to(clue)<.04,
		"a shot is investigated as a location without granting sight")
	subject.brain.profile.patrol = true

func wall_blocks_pulse() -> void:
	await renew()
	var gunner := npc(&"gunner",Vector3(0,0,3.6))
	actor.position = Vector3(-8.1,.03,8.35)
	gunner.position = Vector3(-8.1,.03,6.52)
	gunner.rotation.y = 0.0
	gunner.brain.facing = Vector3.BACK
	await frames(8)
	var ranged_weapon := gunner.brain.combat.weapon
	ranged_weapon.drawn = true
	var ammunition := ranged_weapon.ammo
	ranged_weapon.pulse(actor,.0,false)
	expect(actor.health==100 and ranged_weapon.ammo==ammunition and ranged_weapon.shots==0,
		"muzzle ray validates the solid wall before a confirmed shot")

func localized() -> void:
	await renew()
	world.enabled = false
	var target := npc(&"brawler",Vector3(.06,0,1.6),&"neutral")
	target.infinite = true
	await frames(15)
	for region in BodyRegions.regions():
		var bone := BodyRegions.bone_for(region)
		var point := target.graph.skeleton.to_global(target.graph.skeleton.get_bone_global_pose(target.graph.skeleton.find_bone(bone)).origin)
		var id := world.next_event()
		var ok := target.receive_hit(1.0,Vector3(.21,.10,2.1),point,id,bone,&"claw",actor)
		expect(ok and target.condition.last.region==region and target.condition.last.kind==&"claw" and target.condition.last.source==actor and target.graph.current==BodyRegions.reaction(region),
			"records localized zone %s with its attack, source and pose" % region)
		await frames(52)
	target.restore()
	var rig := target.graph.skeleton
	var shoulder := target.graph.skeleton.find_bone(&"Clavicle_L")
	var hand := target.graph.skeleton.find_bone(&"Hand_R")
	var origin := rig.to_global(rig.get_bone_global_pose(shoulder).origin)
	target.receive_hit(6.0,Vector3(.55,.14,2.92),origin,world.next_event(),&"Clavicle_L",&"fist",actor)
	await frames(35)
	var hand_point := rig.to_global(rig.get_bone_global_pose(hand).origin)
	expect(target.protector.amount>.47 and hand_point.distance_to(target.protector.target_global)<.265,
		"opposite hand reaches toward the shoulder through a gradual procedural layer")
	await frames(160)
	expect(target.protector.amount<.08 and target.state==SandboxDummy.State.IDLE,
		"protective layer releases and the inactive AI target returns to idle")

func morale_and_group() -> void:
	await renew()
	world.attacks_enabled = false
	var subject := npc(&"coward",Vector3(.08,0,3.7),&"hostile")
	subject.brain.morale.value = .35
	await frames(110)
	var escapes := subject.brain.state in [&"retreat",&"flee",&"panic"]
	expect(escapes and subject.position.distance_to(actor.position)>3.5,"coward retreats or flees under perceived pressure")
	subject.position = actor.position+Vector3(.06,0,1.25)
	subject.rotation.y = PI
	subject.brain.facing = Vector3.FORWARD
	subject.brain.morale.value = .03
	subject.brain.phase_left = 0
	await frames(125)
	expect(subject.brain.state==&"surrender" and subject.graph.current==&"npc_hands_up",
		"cornered coward blends into surrendered hands-up pose")
	await renew()
	expect(arena.spawner.rivals(20)==20,"twenty NPCs spawn across the two rival factions")
	var damage := false
	var token_bound := true
	var finite := true
	for i in 900:
		await physics_frame
		if i%10!=0:
			continue
		var melee := {}
		for attacker in world.coordinator.reservations:
			var token: Array = world.coordinator.reservations[attacker]
			if not token[1]:
				melee[token[0]] = int(melee.get(token[0],0))+1
				token_bound = token_bound and int(melee[token[0]])<=world.coordinator.melee_limit
		for target: SandboxDummy in arena.spawner.enemies:
			damage = damage or target.health<target.max_health
			finite = finite and target.position.is_finite()
	expect(damage and token_bound and finite and actor.health==100.0,"rival factions combat autonomously with bounded attack slots")
	arena.handle("reset")
	await frames(12)
	expect(world.enemies.is_empty() and world.coordinator.reservations.is_empty() and world.dropped.is_empty(),
		"reset clears factions, token reservations and dropped props")

func sprint() -> void:
	await renew()
	actor.position = Vector3(0,.035,-20)
	arena.control.stick = Vector2.UP
	arena.control.touch_running = true
	await frames(21)
	expect(not actor.quad_active and actor.get_real_velocity().length()>2.9,
		"standard run begins in a biped stride")
	var transition := false
	var palm_support := false
	var measured_contacts := [0,0]
	var near_floor := [0,0]
	for i in 167:
		await frames(1)
		transition = transition or (actor.graph.quad_mix>.1 and actor.graph.quad_mix<.9)
		palm_support = palm_support or actor.hand_planted.has(true)
		if actor.graph.quad_mix>.96 and actor.graph.feral_long_bound:
			var rig := actor.graph.skeleton
			for side in 2:
				var phase := fposmod(actor.graph.feral_phase+SandboxHero.HAND_PHASE[side],1.0)
				if phase>.08 and phase<.22:
					var center := rig.to_global(rig.get_bone_global_pose(actor.palms[side])*Vector3(0,.075,0))
					measured_contacts[side] += 1
					near_floor[side] += int(center.y-actor.global_position.y<.10)
	expect(actor.quad_active and actor.graph.quad_mix>.96 and transition and palm_support and
		actor.get_real_velocity().length()>9.5,"sustained biped sprint leads to four contacts with palm support")
	expect(measured_contacts[0]>=6 and measured_contacts[1]>=6 and near_floor[0]>=measured_contacts[0]*.78 and
		near_floor[1]>=measured_contacts[1]*.78,
		"both palms reach the ground in mid-support (%d/%d and %d/%d)" % [near_floor[0],measured_contacts[0],near_floor[1],measured_contacts[1]])
	arena.control.touch_running = false
	await frames(18)
	expect(not actor.quad_active and actor.graph.quad_mix<.02 and actor.get_real_velocity().length()>1.9,
		"releasing run returns to biped locomotion while retaining the movement command")
	await renew()
	actor.position = Vector3(0,.035,-20)
	arena.control.stick = Vector2.UP
	arena.control.touch_running = true
	await frames(149)
	arena.control.push(&"jump")
	await frames(25)
	expect(actor.quad_active and actor.airborne and actor.air_feral and not actor.hand_planted.has(true),
		"jump preserves feral momentum while releasing ground supports")
	await renew()
	actor.position = Vector3(-8.1,.035,6.45)
	arena.control.stick = Vector2.UP
	arena.control.touch_running = true
	await frames(100)
	expect(not actor.quad_active and actor.graph.quad_mix<.02 and actor.get_real_velocity().length()<.15,
		"run held against a wall cannot trigger four contacts")
	await renew()
	actor.position = Vector3(-10.5,.036,-17.5)
	arena.control.stick = Vector2.UP
	arena.control.touch_running = true
	var palm_on_slope := false
	var sprint_before_slope := false
	for i in 234:
		await frames(1)
		sprint_before_slope = sprint_before_slope or (actor.quad_active and actor.position.y<.10)
		if actor.quad_active and actor.is_on_floor() and actor.get_floor_normal().y<.98:
			palm_on_slope = palm_on_slope or actor.hand_planted.has(true)
		if actor.position.y>1.10 and actor.position.z>.5:
			break
	expect(sprint_before_slope and palm_on_slope and actor.position.y>1.10,
		"sprint climbs the ramp and keeps a reachable support while on the slope")
	arena.control.touch_running = false
	arena.control.stick = Vector2.ZERO

func lab_step() -> void:
	arena.handle("admin")
	arena.handle("ai_menu")
	await process_frame
	var panel: EnemyAdminPanel = arena.hud.ai_menu
	expect(panel.visible and panel.get_global_rect().end.x<=arena.hud.size.x,
		"AI admin panel opens fully inside the viewport")
	arena.handle("admin")
	arena.handle("power")
	expect(is_equal_approx(root.scaling_3d_scale,.76) and Engine.max_fps==30,
		"lower power mode caps frame rate and reduces 3D render scale")
	arena.handle("power")
	arena.queue_free()
	await process_frame
	var lab: Node = load("res://scenes/damage_lab/damage_lab.tscn").instantiate()
	root.add_child(lab)
	await frames(12)
	lab.set_paused(true)
	var subject: SandboxDummy = lab.actor
	expect(subject!=null,"Damage & Reaction Lab spawns an inspectable NPC")
	if subject!=null:
		lab.simulate()
		var start := subject.elapsed
		lab.step()
		await frames(4)
		expect(paused and subject.elapsed-start>.010 and subject.elapsed-start<.027,
			"Damage Lab advances one physics tick while frame stepping")
	paused = false
	lab.queue_free()
	await process_frame

func run() -> void:
	arena = load("res://scenes/sandbox/sandbox.tscn").instantiate()
	root.add_child(arena)
	actor = arena.hero
	world = arena.intelligence
	arena.settings.sound = false
	await archetypes()
	await ranged()
	await defense()
	await occlusion_and_noise()
	await wall_blocks_pulse()
	await localized()
	await morale_and_group()
	await sprint()
	await lab_step()
	print("Enemy AI and sprint checks ",passes," passes; ",fails.size()," failures ",fails)
	quit(0 if fails.is_empty() else 1)
