class_name EnemyBrain
extends RefCounted

var actor: CharacterBody3D
var profile: EnemyProfile
var world: EnemyWorld
var graph: MotionGraph
var memory := EnemyMemory.new()
var perception := EnemyPerception.new()
var navigation := EnemyNavigation.new()
var morale := EnemyMorale.new()
var utility := EnemyUtility.new()
var combat := EnemyCombat.new()
var traits := {}
var state: StringName = &"idle"
var previous_state: StringName = &"idle"
var reason := ""
var sense_left := 0.0
var individual_traits := true
var think_left := 0.0
var phase_left := 0.0
var decision_age := 0.0
var destination := Vector3.ZERO
var forecast := Vector3.ZERO
var home := Vector3.ZERO
var facing := Vector3.BACK
var patrol_index := 0
var patrol_points := PackedVector3Array()
var gait_key: StringName = &"npc_walk"
var fast_key: StringName = &"npc_run"
var has_panicked := false
var can_taunt_at := 0.0
var next_call_at := 0.0
var fresh_target := false
var relocation := Vector3.ZERO
var relocation_left := 0.0
var relocation_side := 1.0
var search_step := 0
var search_time := 0.0
var search_heading := Vector3.BACK
var lost_position := Vector3.INF
var foot_anchors: Array[Vector3] = [Vector3.ZERO,Vector3.ZERO]
var planted: Array[bool] = [false,false]

func setup(owner: CharacterBody3D, environment: EnemyWorld, data: EnemyProfile, motion: MotionGraph,
		areas: Array[Area3D], identity: int) -> void:
	actor = owner
	world = environment
	profile = data
	graph = motion
	individual_traits = world.variation_enabled
	traits = profile.individual(identity) if individual_traits else profile.traits
	home = actor.global_position
	combat.setup(actor,world,graph,profile,areas)
	sense_left = .025+(identity%9)*.026
	think_left = sense_left*.6
	can_taunt_at = 2.2+float(identity%5)*.81
	facing = actor.global_basis.z
	var right := actor.global_basis.x
	patrol_points = PackedVector3Array([home+facing*2.7,home+facing*2.7+right*2.4,home+right*2.4,home])

func physical_notice(next: StringName) -> void:
	if combat.busy():
		combat.cancel()
	phase_left = 0.0
	if next in [&"ragdoll",&"defeated"] and combat.weapon.drawn:
		combat.weapon.drop(actor.velocity)
		morale.shock(.18,traits)
	set_state(next,"Stato fisico prioritario")
	forecast = Vector3.ZERO
	planted.fill(false)

func set_state(next: StringName, explanation: String) -> void:
	if next!=state:
		previous_state = state
		state = next
		if next==&"surrender":
			actor.set_meta(&"unavailable",true)
		elif previous_state==&"surrender":
			actor.set_meta(&"unavailable",false)
		decision_age = 0.0
	reason = explanation

func on_impact(impulse: Vector3, source: CharacterBody3D, point: Vector3, kind: StringName) -> void:
	memory.provoke(source,world.simulation_time,point)
	var power := impulse.length()*.065+(.10 if kind==&"claw" else .05 if kind==&"pulse" else .0)
	morale.shock(power*(1.16-float(traits.tolerance)*.46),traits)
	combat.aimed = false
	if combat.busy():
		combat.cancel()

func tick(delta: float) -> Vector3:
	decision_age += delta
	if individual_traits!=world.variation_enabled:
		individual_traits = world.variation_enabled
		traits = profile.individual(actor.identity) if individual_traits else profile.traits
	if not world.enabled or world.difficulty==0:
		if combat.busy():
			combat.cancel()
			graph.fade_action()
		set_state(&"idle","AI disattivata")
		forecast = Vector3.ZERO
		return forecast
	combat.tick(delta)
	var now := world.simulation_time
	var far := actor.global_position.distance_squared_to(world.hero.global_position)>256.0
	var perceptive_tick := .28 if far and not combat.busy() else .16
	var difficulty_reaction := [.75,.54,.32,.22][world.difficulty] as float
	sense_left -= delta
	if sense_left<=0.0:
		sense_left = perceptive_tick
		var recognized_before := memory.visible
		var last_confirmed := memory.last_position
		perception.sense(actor,world,profile,memory,difficulty_reaction*(1.23-float(traits.reaction)*.49),perceptive_tick)
		if world.fear_enabled and perception.alarm>.0:
			morale.shock(perception.alarm,traits)
		if memory.visible and not recognized_before:
			fresh_target = true
			search_step = 0
			lost_position = Vector3.INF
		elif recognized_before and not memory.visible:
			lost_position = last_confirmed
			search_heading = facing
			search_step = 0
			search_time = 0.0
		if memory.visible and profile.patrol and now>=next_call_at:
			world.sound(&"call",memory.last_position,8.0,actor)
			next_call_at = now+2.35
	morale.update(traits,memory.friends,memory.visible,delta)
	var known := is_instance_valid(memory.target)
	var last := memory.last_position if known else memory.heard_position
	var direction := EnemyNavigation.planar(last-actor.global_position)
	var distance := direction.length() if known else INF
	var heard := now<memory.heard_until and direction.length()>.32
	phase_left = maxf(0,phase_left-delta)
	think_left -= delta
	var fear_value := morale.fear(traits,memory.friends) if world.fear_enabled and not profile.is_task_force() else 0.0
	if fear_value<.18:
		has_panicked = false
	if state==&"surrender" and fear_value<.36 and not memory.visible:
		phase_left = 0
		graph.fade_action()
		set_state(&"idle","A minaccia passata ritrova calma")
	if combat.busy():
		set_state(combat.action,"Azione in corso")
		forecast = combat.desired_movement()
		if combat.action in [&"aim",&"draw",&"reload"] and memory.visible and direction.length_squared()>.03:
			facing = direction.normalized()
		return forecast
	if is_locked(fear_value):
		return Vector3.ZERO
	var attack_enabled := world.attacks_enabled and not world.navigation_only
	var ranged := profile.armed and world.weapons_enabled and not combat.weapon.lost and attack_enabled
	var threatening: bool = memory.visible and distance<1.6 and memory.target.has_method(&"attack_telegraph") and memory.target.attack_telegraph()
	if relocation_left > 0.0:
		relocation_left -= delta
		if memory.visible and distance > 2.0 and EnemyNavigation.planar(relocation - actor.global_position).length_squared() > .36:
			set_state(&"reposition","Cambia posizione dopo lo sparo")
			forecast = move_for_state(delta,known,heard,last,direction,distance)
			return forecast
		relocation_left = 0.0
	if think_left<=0.0:
		think_left = .16 if not far else .26
		var aligned := direction.length_squared()>.015 and actor.global_basis.z.dot(direction.normalized())>.62
		var eligible: bool = combat.cooldown<=0.0 and morale.energy>.24 and actor.condition.combat_capacity>.40
		var melee_range := 1.24 if profile.style==&"runner" else 1.30 if profile.style==&"brute" else 1.12
		var close := distance<melee_range and aligned
		var context := {
			"fear":fear_value,"style":profile.style,"patrol":profile.patrol,
			"distance":distance,"known":known,"visible":memory.visible,
			"heard":heard,"fresh_sound":heard and memory.heard_until-now>2.66,
			"new_panic":not has_panicked,"danger":known or heard,
			"cornered":navigation.blocked_for>.26,
			"in_ring":distance<2.8,"in_strike":close,"advance":eligible and attack_enabled and
				(not ranged or combat.weapon.lost) and distance>melee_range and
				world.coordinator.available(actor,memory.target,false),
			"ready":eligible and attack_enabled and (not ranged or distance<1.3) and world.coordinator.available(actor,memory.target,false),
			"armed":ranged,"can_draw":ranged and not combat.weapon.drawn and distance<profile.range_m,
			"must_reload":ranged and combat.weapon.drawn and combat.weapon.ammo==0,
			"aim_ready":ranged and combat.weapon.drawn and distance>1.85 and distance<profile.range_m and aligned and
				eligible and combat.weapon.ammo>0 and world.coordinator.available(actor,memory.target,true),
			"aimed":combat.aimed,"threat":threatening,"can_defend":attack_enabled and combat.defense_cooldown<=0.0 and
				(world.difficulty>=2 or float(traits.discipline)>.67),
			"hurt":actor.condition.guard_time>.22 and actor.condition.combat_capacity<.79,
			"can_taunt":attack_enabled and now>=can_taunt_at and morale.value>.76 and not threatening and not close,
		}
		var decision := utility.choose(context,traits,state)
		if fresh_target and decision in [&"approach",&"reposition"] and decision_age>.38:
			decision = &"alerted"
			utility.explanation = "Riconosce un contatto visivo nuovo"
		fresh_target = false
		commit(decision)
	forecast = move_for_state(delta,known,heard,last,direction,distance)
	return forecast

func is_locked(fear_value: float) -> bool:
	if state==&"surrender" and (phase_left>0 or fear_value>.35):
		if phase_left<=0 and graph.current!=&"npc_hands_up":
			graph.play(&"npc_hands_up",.12,.15)
		return true
	return phase_left>0.0

func commit(next: StringName) -> void:
	if next in [&"attack",&"defend",&"dodge",&"draw",&"aim",&"fire",&"reload"]:
		if combat.start(next,memory.target,world.difficulty,memory.target==memory.last_attacker):
			set_state(next,utility.explanation)
			morale.energy = maxf(0,morale.energy-(.18 if next==&"attack" else .08))
		return
	var changed := next!=state
	set_state(next,utility.explanation)
	if not changed:
		return
	var action_clip: StringName
	match next:
		&"alerted": action_clip = &"npc_combat_enter"
		&"taunt":
			action_clip = &"npc_taunt"
			can_taunt_at = world.simulation_time+9.0
		&"hesitate": action_clip = &"npc_hesitation"
		&"panic":
			action_clip = &"npc_panic"
			has_panicked = true
		&"surrender":
			action_clip = &"npc_surrender"
			combat.weapon.drop(actor.velocity)
	if action_clip!=&"":
		graph.play(action_clip,.095,.13)
		phase_left = graph.duration
	if next==&"idle" and world.simulation_time>can_taunt_at+12.0 and profile.patrol:
		graph.play(&"npc_look_around",.19,.25)
		can_taunt_at = world.simulation_time

func queue_relocation(opponent: CharacterBody3D) -> void:
	var radial := EnemyNavigation.planar(actor.global_position - opponent.global_position)
	var radius := clampf(radial.length(), 3.75, 5.2)
	relocation = opponent.global_position + radial.normalized().rotated(Vector3.UP, .58 * relocation_side) * radius
	relocation_side *= -1.0
	relocation_left = 1.20

func move_for_state(delta: float, known: bool, heard: bool, last: Vector3, offset: Vector3, distance: float) -> Vector3:
	var speed: float = profile.speed*actor.condition.move_capacity
	var focus := offset.normalized() if offset.length_squared()>.02 else facing
	if memory.visible and state not in [&"flee",&"panic"]:
		facing = focus
	gait_key = &"npc_brute_walk" if profile.style==&"brute" else &"npc_walk"
	fast_key = &"npc_runner_run" if profile.style==&"runner" else &"npc_run"
	match state:
		&"patrol":
			destination = patrol_points[patrol_index]
			if actor.global_position.distance_squared_to(destination)<.40 or navigation.arrived_near(actor.global_position,destination):
				patrol_index = (patrol_index+1)%patrol_points.size()
			gait_key = &"npc_patrol"
			speed *= .61
		&"investigate":
			destination = last
			gait_key = &"npc_investigate"
			speed *= .62
		&"suspicious":
			if heard:
				facing = focus
			return Vector3.ZERO
		&"chase":
			destination = last
			speed *= 1.19
			if not memory.visible and lost_position != Vector3.INF:
				destination = search_for_contact(delta)
				if search_step>0:
					speed *= .61
					gait_key = &"npc_investigate"
			if distance>4.5 and profile.style not in [&"brute",&"runner"] and search_step==0:
				fast_key = &"npc_sprint"
		&"approach":
			var radius := 5.3 if profile.armed and combat.weapon.drawn and not combat.weapon.lost else .78
			destination = last-focus*radius
			speed *= .78 if distance<3.0 else 1.12
		&"reposition":
			if relocation_left > 0.0:
				destination = relocation
			else:
				destination = world.coordinator.slot_position(actor,memory.target,last,1.34)
				if distance<1.20:
					destination = last-focus*1.13
				speed *= .57
		&"retreat",&"flee":
			var perpendicular := Vector3(-focus.z,0,focus.x)*(1.0 if actor.get_instance_id()%2==0 else -1.0)
			destination = actor.global_position-focus*(4.6 if state==&"flee" else 2.0)+perpendicular*.94
			destination = world.constrain(destination)
			if state==&"flee":
				fast_key = &"npc_flee"
				speed *= 1.48
			else:
				gait_key = &"npc_backpedal"
				fast_key = gait_key
				speed *= .80
		&"protect":
			gait_key = &"npc_hurt_walk"
			fast_key = gait_key
			if not known or distance>3.0:
				return Vector3.ZERO
			destination = actor.global_position-focus*1.1
			speed *= .54
		_:
			return Vector3.ZERO
	var velocity := navigation.steer(actor,world,destination,speed,delta)
	if not memory.visible or state==&"flee":
		if velocity.length_squared()>.05:
			facing = velocity.normalized()
	if combat.weapon.drawn and not combat.weapon.lost and world.weapons_enabled and state not in [&"flee",&"protect",&"retreat"]:
		gait_key = &"npc_armed_walk"
		fast_key = &"npc_armed_run"
	elif state==&"reposition" and memory.visible:
		var cross := actor.global_basis.x.dot(velocity)
		if absf(cross)>.35:
			gait_key = &"npc_strafe_right" if cross<0 else &"npc_strafe_left"
			fast_key = gait_key
	return velocity

func search_for_contact(delta: float) -> Vector3:
	var p := actor.global_position
	if search_step==0:
		if EnemyNavigation.planar(p-lost_position).length_squared() > .58 and not navigation.arrived_near(p,lost_position):
			return lost_position
		search_step = 1
		graph.play(&"npc_look_around",.13,.14)
		graph.preserve_stride(&"npc_look_around")
	var wait := .52 if profile.style==&"runner" else .85 if profile.style==&"brute" else .72
	search_time += delta
	if search_time > wait*2.9:
		memory.target = null
		memory.heard_until = -INF
		lost_position = Vector3.INF
		search_step = 0
		return p
	var side := 1.0 if actor.identity%2==0 else -1.0
	if search_time < wait:
		facing = search_heading.rotated(Vector3.UP,side*.88)
		return p
	search_step = 2
	var depth := 2.45 if profile.style==&"runner" else 1.26 if profile.style==&"brute" else 1.82
	return world.constrain(lost_position+search_heading*depth+
		search_heading.cross(Vector3.UP)*side*.85)

func assign_gait() -> void:
	if graph.gait_walk.animation!=gait_key:
		graph.gait_walk.animation = gait_key
	if graph.gait_run.animation!=fast_key:
		graph.gait_run.animation = fast_key

func guard() -> int:
	if state in [&"idle",&"patrol",&"suspicious",&"flee",&"surrender"] or not world.enabled or world.difficulty==0:
		return 0
	return 2 if combat.weapon.drawn and not combat.weapon.lost and world.weapons_enabled else 1

func stride(delta: float, ankles: Array[int], speed: float) -> void:
	var skeleton := graph.skeleton
	var floor := actor.get_floor_normal() if actor.is_on_floor() else Vector3.UP
	var inverse := skeleton.global_basis.inverse()
	var slope := floor.y>.5 and floor.y<.995
	for i in 2:
		var contact := fposmod(graph.gait_phase+.5*i,1.0)
		var duty := lerpf(.56,.43,graph.run_mix)
		var stance := actor.is_on_floor() and contact<duty and (graph.current==&"" or graph.upper_only)
		stance = stance and speed>(.46 if planted[i] else .63)
		var ankle := skeleton.to_global(skeleton.get_bone_global_pose(ankles[i]).origin)
		var corrected := Vector3.ZERO
		var tilt := Quaternion.IDENTITY
		if stance:
			if not planted[i]:
				foot_anchors[i] = ankle
				world.sound(&"step",ankle,2.4 if speed<2.5 else 4.7,actor)
			var weight := smoothstep(.01,.17,contact/duty)*(1-smoothstep(.71,1.,contact/duty))
			var slow_catch := smoothstep(.44,.95,speed)
			var slide := EnemyNavigation.planar(foot_anchors[i]-ankle).limit_length(.165)*weight*slow_catch
			if slope:
				var planar_offset := EnemyNavigation.planar(ankle-actor.global_position)
				slide.y = clampf(-floor.dot(planar_offset)/floor.y,-.115,.115)*weight
				var up := (inverse*Vector3.UP).normalized()
				var normal := (inverse*floor).normalized()
				var limit := deg_to_rad(13.0)/up.angle_to(normal)
				tilt = Quaternion.IDENTITY.slerp(Quaternion(up,normal),weight*minf(1.0,limit))
			corrected = inverse*slide
		planted[i] = stance
		var blend := 1-exp(-38*delta)
		graph.pose.feet[i] = graph.pose.feet[i].lerp(corrected,blend)
		graph.pose.foot_tilts[i] = graph.pose.foot_tilts[i].slerp(tilt,blend)
	graph.pose.place_feet()
