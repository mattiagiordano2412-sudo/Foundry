class_name SandboxHero
extends CharacterBody3D

signal stepped(point: Vector3, load: float)
signal touched_down(point: Vector3, speed: float)

const MODEL: PackedScene = preload("res://assets/characters/player.glb")
const Finish := preload("res://scripts/graphics/production_finish.gd")
var tuning: SandboxTuning
var controls: SandboxInput
var camera_yaw := 0.0
var graph := MotionGraph.new()
var claws := ClawRig.new()
var combat := SandboxCombat.new()
var capsule: CollisionShape3D
var visual: Node3D
var ground_memory := 0.0
var jump_window := 0.0
var takeoff := -1.0
var airborne := false
var falling_clip := false
var idle_guard := 0.0
var last_planar := Vector3.ZERO
var foot_ray := PhysicsRayQueryParameters3D.new()
var was_moving := false
var pivot_pending := false
var ankles: Array[int] = []
var foot_anchors: Array[Vector3] = [Vector3.ZERO,Vector3.ZERO]
var planted: Array[bool] = [false,false]
var turn_speed := 0.0
var support_impact := Vector2i(-1,-1)
var support_point := Vector3.ZERO
var support_ankle := -1
var harm := HurtboxRig.new()
var health := 100.0
var defeat_input_cleared := false
var defeat_clip: StringName = &"fall_back"
var movement_multiplier := 1.0
var damage_taken_multiplier := 1.0
var condition := LocalCondition.new()
var last_hit := -1
var sprint_charge := 0.0
var sprint_recover := 0.0
var quad_active := false
var air_pace := 0.0
var air_feral := false
const HAND_PHASE := [.08,.13]
const FOOT_PHASE := [.53,.65]
const FERAL_HAND_DUTY := .27
var palms: Array[int] = []
var hand_anchor: Array[Vector3] = [Vector3.ZERO,Vector3.ZERO]
var hand_planted: Array[bool] = [false,false]
var palm_ray := PhysicsRayQueryParameters3D.new()

func attack_telegraph() -> bool:
	return not combat.active.is_empty() and combat.phase()<.53

func receive_hit(damage: float, impulse: Vector3, contact: Vector3, strike: int, zone: StringName,
		kind: StringName, source: CharacterBody3D) -> bool:
	if health<=0.0 or strike==last_hit:
		return false
	last_hit = strike
	health = maxf(0,health-damage*damage_taken_multiplier)
	condition.register(zone,contact,impulse,kind,source,0,graph.current,impulse.length())
	var local := global_basis.inverse()*impulse
	graph.pose.impulse(local,(to_local(contact)-Vector3.UP*.94).limit_length(.43))
	if health<=0.0:
		defeat_clip = &"fall_front" if local.z>.15 else &"fall_back"
		set_meta(&"unavailable",true)
	return true


func setup(input: SandboxInput, settings: SandboxTuning) -> void:
	controls = input
	tuning = settings
	set_meta(&"faction",&"player")
	collision_layer = 2
	collision_mask = 1 | 2
	floor_snap_length = 0.24
	floor_max_angle = deg_to_rad(48)
	floor_constant_speed = true
	safe_margin = 0.006
	capsule = CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = 0.28
	shape.height = 1.69
	capsule.shape = shape
	capsule.position.y = 0.855
	add_child(capsule)
	visual = MODEL.instantiate() as Node3D
	add_child(visual)
	Finish.dress(visual,0,Color.WHITE)
	add_child(graph)
	graph.setup(visual,true)
	for name in [&"Foot_L",&"Foot_R"]:
		ankles.append(graph.skeleton.find_bone(name))
	for name in [&"Hand_L",&"Hand_R"]:
		palms.append(graph.skeleton.find_bone(name))
	add_child(claws)
	claws.setup(graph)
	claws.motion.connect(on_claw_motion)
	add_child(combat)
	combat.setup(self,graph,claws,settings)
	add_child(harm)
	harm.setup(self,graph.skeleton,16,1.0,1.0,1.42)
	foot_ray.collision_mask = 1
	palm_ray.collision_mask = 1

func on_claw_motion(clip: StringName) -> void:
	graph.play(clip,.065,.09,String(clip).ends_with("_moving"))
	idle_guard = maxf(idle_guard,1.30)

func _physics_process(delta: float) -> void:
	if controls == null:
		return
	condition.tick(delta)
	if health<=0.0:
		tick_defeat(delta)
		return
	var command := controls.move_vector()
	var running := controls.running()
	var grounded := is_on_floor()
	var local := Vector3(-command.x,0,-command.y).rotated(Vector3.UP,camera_yaw)
	ground_memory = tuning.coyote_time if grounded else maxf(0,ground_memory-delta)
	if controls.take(&"jump"):
		jump_window = tuning.jump_buffer
	if controls.take(&"claws"):
		claws.request()
		combat.request_mode_switch()
	var attack_request := controls.consume_attack(delta,tuning.attack_hold)
	if combat.paused_for>0.0:
		if attack_request>0:
			combat.buffer(attack_request==2)
		combat.paused_for = maxf(0.0,combat.paused_for-delta) if combat.paused_for>delta+0.00001 else 0.0
		return
	if controls.attack_started:
		controls.attack_started = false
		if grounded and command.length()<.10 and idle_guard<=0 and claws.stable() and not combat.committed():
			var prefix := "claw_" if claws.state==ClawRig.State.EXTENDED else "unarmed_"
			graph.play(StringName(prefix+"combat_enter"),.055,.085)
			idle_guard = 1.45
	var quad_interrupted := (attack_request>0 or not controls.attack_pointers.is_empty() or
		not claws.stable() or claws.wanted!=(claws.state==ClawRig.State.EXTENDED) or combat.committed())
	update_sprint(delta,local,running,grounded,quad_interrupted)
	var pace := tuning.walk_speed
	if running:
		var biped_speed := lerpf(tuning.run_speed,tuning.biped_sprint_speed,smoothstep(.57,.98,local.length()))
		pace = lerpf(biped_speed,tuning.quad_speed,graph.quad_mix)
	var desired := local*pace*movement_multiplier
	if (airborne or not grounded) and air_pace>0 and running and local.length()>.83:
		desired = local.normalized()*air_pace
	if attack_request>0:
		combat.buffer(attack_request==2)
	var horizontal := Vector2(velocity.x,velocity.z).length()
	var stride_requested := horizontal>.55 or desired.length()>.85
	claws.tick(delta,not combat.committed() and grounded and takeoff<0,stride_requested,idle_guard>0)
	if stride_requested and not claws.stable():
		graph.preserve_stride(claws.active_clip)
	var dash := running and (horizontal>tuning.walk_speed*.92 or desired.length()>3.5)
	combat.tick_intent(delta,grounded and takeoff<0 and not airborne,not grounded and takeoff<0,dash,command.x,quad_active,local)
	if combat.recovering and grounded and (horizontal>.20 or desired.length_squared()>.08) and String(graph.current).ends_with("_recovery"):
		# Once momentum resumes, let the legs take a real step under the
		# arm follow-through instead of sliding in the grounded recovery pose.
		graph.preserve_stride(graph.current)
	var locked := not combat.active.is_empty()
	if jump_window > 0.0 and ground_memory > 0.0 and takeoff < 0.0 and not locked and claws.stable():
		air_feral = quad_active and graph.quad_mix>.38
		takeoff = (.075 if air_feral else .10) if grounded else .017
		jump_window = 0.0
		ground_memory = 0.0
		graph.play(&"feral_jump_takeoff" if air_feral else (&"jump_run" if horizontal>3.1 else &"jump_takeoff"),0.045,0.065)
	jump_window = maxf(0, jump_window-delta)
	if takeoff >= 0.0:
		takeoff -= delta
		if takeoff <= 0.0:
			takeoff = -1.0
			air_pace = horizontal
			velocity.y = sqrt(2.0*tuning.gravity*tuning.jump_height)
			airborne = true
			falling_clip = false
			ground_memory = 0.0
	if not grounded or velocity.y > 0:
		velocity.y -= tuning.gravity * delta
	var previous_heading := rotation.y
	var aim := combat.aim_vector() if locked else Vector3.ZERO
	if aim.length_squared()>.0025:
		var heading := atan2(aim.x,aim.z)
		var first_window: Array = combat.active.impacts[0]
		var until_contact := float(first_window[1])*graph.duration-graph.action_time
		var error := absf(angle_difference(rotation.y,heading))
		var rate := maxf(tuning.aim_turn_rate,error/maxf(delta,until_contact))
		rotation.y = rotate_toward(rotation.y,heading,rate*delta)
	var planar := Vector3(velocity.x,0,velocity.z)
	if locked:
		desired = combat.motion_velocity(planar,desired,aim)
		if grounded and combat.active.context=="ground":
			var moving := maxf(horizontal,desired.length())>.20
			if combat.can_keep_stride() and moving:
				graph.preserve_stride(combat.active_name)
			elif not combat.can_keep_stride():
				graph.set_action_stride(combat.active_name,moving and combat.stride_weight(combat.phase())>.16)
	var traction := (tuning.acceleration if command.length() > 0.09 else tuning.braking)
	if locked and grounded and combat.active.context=="ground" and not combat.can_keep_stride() and desired.length_squared()<.04:
		traction = maxf(traction,tuning.braking*1.6)
	if locked and grounded and combat.can_keep_stride() and desired.dot(planar)<0.0:
		traction = maxf(traction,tuning.braking*1.35)
	if not grounded or airborne:
		traction *= tuning.air_control
	planar = planar.move_toward(desired, traction*delta)
	velocity.x = planar.x
	velocity.z = planar.z
	var is_moving := desired.length() > 0.32
	if is_moving and not locked:
		var target := atan2(desired.x, desired.z)
		var heading := angle_difference(rotation.y, target)
		var max_turn := 9.0 if running else 12.6
		var forward_speed := maxf(0.0,planar.dot(global_basis.z))
		var turn_limit := lerpf(max_turn,max_turn*.68,smoothstep(1.0,4.7,forward_speed))
		rotation.y = rotate_toward(rotation.y,target,delta*turn_limit)
		var stride_clip := &"run_start" if running else &"walk_start"
		var restarting := not was_moving and graph.current in [&"walk_stop",&"run_stop",&"feral_sprint_stop"]
		var pace_changed := graph.current in [&"walk_start",&"run_start"] and graph.current!=stride_clip
		if grounded and not airborne and takeoff<0 and claws.stable() and (graph.current==&"" or restarting or pace_changed):
			if restarting or pace_changed:
				graph.play(stride_clip,.10,.18)
			elif absf(heading) > 2.05 and was_moving and not pivot_pending and planar.length() > 0.55:
				graph.play(&"pivot_180", 0.11, 0.34)
				pivot_pending = true
			elif absf(heading) > 0.97 and planar.length() < 1.25:
				graph.play(&"turn_left" if heading > 0 else &"turn_right", 0.10, 0.19)
			elif not was_moving:
				graph.play(stride_clip,.10,.18)
		if grounded and not airborne and takeoff<0 and graph.current in [&"turn_left",&"turn_right",&"pivot_180"] and graph.action_time>=minf(.18,graph.duration*.34) and absf(heading)<.52 and planar.length_squared()>.32:
			graph.preserve_stride(graph.current)
		if absf(heading) < 0.40:
			pivot_pending = false
	elif was_moving and grounded and not locked and takeoff<0 and graph.current in [&"",&"walk_start",&"run_start"]:
		var stop := &"run_stop" if horizontal>2.8 or graph.current==&"run_start" else &"walk_stop"
		graph.play(stop,.10,.20)
	if not is_moving and not locked and grounded and planar.length_squared()<.04:
		pivot_pending = false
	was_moving = is_moving
	var raw_turn := angle_difference(previous_heading,rotation.y)/maxf(delta,.001)
	turn_speed = lerpf(turn_speed,raw_turn,1.0-exp(-20.0*delta))
	var previous_y := velocity.y
	move_and_slide()
	if air_pace>0 and not is_on_floor() and is_on_wall():
		air_pace = minf(air_pace,Vector2(velocity.x,velocity.z).length())
	if not is_on_floor() and takeoff < 0.0:
		if not airborne:
			air_pace = Vector2(velocity.x,velocity.z).length()
			air_feral = quad_active and graph.quad_mix>.38
		var jumping := graph.current in [&"jump_takeoff",&"jump_run",&"feral_jump_takeoff"] and graph.action_time>.12
		if not locked and (not airborne or jumping):
			graph.play(&"feral_jump_airborne" if air_feral else &"jump_airborne",0.10,0.01)
		airborne = true
		if velocity.y < -0.75 and not falling_clip and not locked:
			graph.play(&"feral_jump_fall" if air_feral else &"jump_fall",0.11,0.01)
			falling_clip = true
	elif is_on_floor() and airborne and previous_y < 0:
		combat.land()
		var feral_land := air_feral and quad_active and running and local.length()>.83
		if feral_land or previous_y < -1.65:
			graph.pose.landing(-previous_y)
			if previous_y < -2.0:
				touched_down.emit(global_position,-previous_y)
			var landing := &"feral_jump_landing" if feral_land else (&"jump_land_hard" if previous_y < -5.85 else &"jump_land_soft")
			graph.play(landing,.045,.12)
		elif graph.current in [&"jump_airborne",&"jump_fall"]:
			# The initial floor snap and small terrain steps should not play
			# a full landing clip over walking or a standing start.
			graph.fade_action()
		air_pace = 0.0
		air_feral = false
		airborne = false
		falling_clip = false
	var actual := get_real_velocity()
	var speed := Vector2(actual.x,actual.z).length()
	var landing_recoil := (String(graph.current).begins_with("jump_land_") or graph.current==&"feral_jump_landing") and graph.action_time>=minf(.16,graph.duration*.44)
	if landing_recoil and is_on_floor() and speed>1.25 and stride_requested:
		# Keep the initial compression and let the next step catch the body
		# while the head and shoulders complete the landing follow-through.
		graph.preserve_stride(graph.current)
	var actual_planar := Vector3(actual.x,0,actual.z)
	var local_acceleration := global_basis.inverse() * ((actual_planar-last_planar)/maxf(delta,.001))
	last_planar = actual_planar
	var turn_load := clampf(turn_speed/8.0,-1.0,1.0)*smoothstep(.20,3.8,speed)
	var front_load := clampf(local_acceleration.z*.009,-.15,.16)
	var side_load := clampf(local_acceleration.x*.008,-.13,.13)
	var lean := Vector3(front_load,turn_load*0.075,-(side_load+turn_load*.13))
	var weight := Vector3(clampf(side_load*.17+turn_load*.025,-.034,.034),0,front_load*.24)
	if locked or airborne:
		lean *= .40
		weight *= .28
	elif graph.quad_mix>.0:
		lean.x *= lerpf(1.0,.38,graph.quad_mix)
		lean.z *= lerpf(1.0,1.35,graph.quad_mix)
	if quad_active and graph.quad_time<.68:
		var transfer := smoothstep(.02,.31,graph.quad_time)*(1.0-smoothstep(.33,.68,graph.quad_time))
		lean.x -= .16*transfer
		weight.z += .026*transfer
	if locked:
		idle_guard = 1.8
	elif idle_guard>0:
		idle_guard = maxf(0,idle_guard-delta)
		if idle_guard==0 and graph.current==&"" and speed<.18 and is_on_floor():
			var prefix := "claw_" if claws.state==ClawRig.State.EXTENDED else "unarmed_"
			graph.play(StringName(prefix+"combat_exit"),.09,.12)
	var animation_delta := delta if combat.paused_for <= 0.0 else 0.0
	var armed := claws.state==ClawRig.State.EXTENDED
	var step_direction := Vector2.UP
	if is_on_floor() and graph.quad_mix<.30 and speed>.32:
		var step := global_basis.inverse() * actual_planar
		step_direction = Vector2(step.x,-step.z).normalized()
	graph.tick(animation_delta,speed,tuning.walk_speed,tuning.run_speed,
		2 if armed else 1 if idle_guard>0 else 0, .35 if armed and idle_guard<=0 else 1.0,step_direction)
	graph.pose.drive(animation_delta,lean,weight)
	graph.pose.apply(animation_delta)
	apply_strike_transfer()
	terrain_follow(animation_delta,speed,not airborne and is_on_floor())
	graph.pose.place_feet()
	aim_claws_in_stride(speed)
	if graph.quad_mix>.60 and is_on_floor() and not airborne and takeoff<0 and not quad_interrupted and gait_allows_hand_plant() and speed>4.5:
		plant_sprinting_hands()
	else:
		hand_planted.fill(false)
	claws.sync_pose()
	combat.sample_pose()
	harm.sync_pose()

func tick_defeat(delta: float) -> void:
	# Inputs still arrive before the checkpoint reset, but the defeated
	# fighter must not jump, steer or finish an existing damage sweep.
	controls.take(&"jump")
	controls.take(&"claws")
	controls.cancel_attack()
	if not defeat_input_cleared:
		defeat_input_cleared = true
		combat.release_interrupted_attack()
		graph.four_contact(false,true)
		graph.play(defeat_clip,.055,.01)
		quad_active = false
		takeoff = -1.0
		hand_planted.fill(false)
	var planar := Vector2(velocity.x,velocity.z).move_toward(Vector2.ZERO,tuning.braking*1.6*delta)
	velocity.x = planar.x
	velocity.z = planar.y
	if not is_on_floor():
		velocity.y -= tuning.gravity*delta
	move_and_slide()
	# Retain the last grounded silhouette instead of blending back to idle before respawn.
	var decay := delta
	if graph.current==defeat_clip:
		decay = clampf(graph.duration-.038-graph.action_time,0.0,delta)
	graph.tick(decay,0.0,tuning.walk_speed,tuning.run_speed)
	graph.pose.drive(decay,Vector3.ZERO,Vector3.ZERO)
	graph.pose.apply(decay)
	claws.sync_pose()
	harm.sync_pose()

func apply_strike_transfer() -> void:
	if not is_on_floor() or not graph.upper_only or not combat.can_keep_stride():
		return
	var progress := combat.phase()
	var force := lerpf(.65,1.0,smoothstep(1.75,4.7,float(combat.active.force)))*tuning.strike_weight
	for window: Array in combat.active.impacts:
		var opens := float(window[1])
		var closes := float(window[2])
		if progress<opens-.14 or progress>closes+.15:
			continue
		var hand := int(window[0]) if int(window[0])<2 else int(combat.active.hand)
		var side := 1.0 if hand==0 else -1.0
		var coil := sin(PI*smoothstep(opens-.14,opens,progress))
		var drive := smoothstep(opens-.052,opens+.025,progress)*(1.0-smoothstep(closes,closes+.15,progress))
		# Keep the locomotion legs and send the strike through the hip.
		var rig_space := graph.skeleton.global_basis.inverse()*global_basis
		graph.pose.add_offset(&"Pelvis",rig_space*Vector3(-side*.039*drive,-.037*coil-.022*drive,.062*drive-.027*coil)*force)
		graph.pose.add_rotation(&"Pelvis",rig_space*Vector3(0,side*(.21*drive-.13*coil),side*.085*drive)*force)
		break

func terrain_follow(delta: float, speed: float, grounded: bool) -> void:
	var rig := graph.skeleton
	var gait_visible := graph.current==&"" or graph.upper_only or String(graph.current).begins_with("idle_")
	var mix := graph.run_mix
	var hip_drop := .034*mix*smoothstep(3.2,5.7,speed)*(1.0-graph.quad_mix) if grounded and gait_visible else 0.0
	var duty := lerpf(lerpf(lerpf(.56,.43,mix),.56,graph.direction_mix),.25,graph.quad_mix)
	var biped_contact := graph.quad_mix<.30
	var stance_start := .46 if biped_contact else .68
	var stance_hold := .34 if biped_contact else .51
	var rig_inverse := rig.global_basis.inverse()
	var local_up := (rig_inverse*Vector3.UP).normalized()
	graph.pose.add_offset(&"Pelvis",rig_inverse*Vector3.DOWN*hip_drop)
	var support := -1
	var impact_index := 0
	var attack_grip := 0.0
	var carried_support := -1
	var carried_grip := 0.0
	var carried_point := support_point
	if grounded and not graph.upper_only and combat.active.get("context","")=="ground" and combat.active.get("style","")!="spin":
		var progress := combat.phase()
		var windows: Array = combat.active.impacts
		if windows.size()>1 and progress>=(float(windows[0][2])+float(windows[1][1]))*.5:
			impact_index = 1
		var window: Array = windows[impact_index]
		var opens := float(window[1])
		var closes := float(window[2])
		if combat.chain>1 and support_impact.x==combat.strike_id-1:
			carried_support = support_ankle
			carried_grip = .76*(1.0-smoothstep(.03,opens-.12,progress))
		if progress>=opens-.14:
			# The opposing leg receives the weight. A second strike can transfer
			# support, and the rear foot remains free to perform the authored roll.
			var hand := int(window[0]) if int(window[0])<2 else int(combat.active.hand)
			support = 1-hand
			attack_grip = smoothstep(opens-.14,opens-.03,progress)*(1.0-smoothstep(closes+.02,closes+.17,progress))
	for i in 2:
		var correction := Vector3.UP*hip_drop
		var tilt := Quaternion.IDENTITY
		var support_weight := 0.0
		var heel_supported := false
		if grounded:
			var phase := fposmod(graph.feral_phase+FOOT_PHASE[i],1.0) if graph.quad_mix>.60 else fposmod(graph.gait_phase+.5*i,1.0)
			var point := rig.to_global(rig.get_bone_global_pose(ankles[i]).origin)
			foot_ray.from = point + Vector3.UP*.21
			foot_ray.to = point - Vector3.UP*.45
			var contact := get_world_3d().direct_space_state.intersect_ray(foot_ray)
			if not contact.is_empty():
				var hit_point: Vector3 = contact.position
				var hit_normal: Vector3 = contact.normal
				var heel_gap := point.y-hit_point.y
				heel_supported = heel_gap>=-.14 and heel_gap<=.32 and hit_normal.dot(Vector3.UP)>=cos(floor_max_angle)
				var contact_weight := 1.0-smoothstep(.13,.25,point.y-global_position.y)
				correction.y += clampf(contact.position.y-global_position.y,-.16,.22)*contact_weight
				if gait_visible:
					# Retain the animated toe roll and only tilt against the ramp
					# while the foot is near its planted part of the stride.
					var stance_weight := 1.0-smoothstep(duty*.74,duty,phase) if speed>stance_start else 1.0
					var normal := (rig_inverse*Vector3(contact.normal)).normalized()
					var tilt_angle := local_up.angle_to(normal)
					if tilt_angle>.01:
						tilt = Quaternion.IDENTITY.slerp(Quaternion(local_up,normal),
							contact_weight*stance_weight*minf(1.0,deg_to_rad(14.0)/tilt_angle))
			var stance := heel_supported and phase<duty and gait_visible and speed>(stance_hold if planted[i] else stance_start)
			if stance and (not planted[i] or point.distance_squared_to(foot_anchors[i])>.23):
				foot_anchors[i] = point
				if not planted[i] and phase < .13 and not contact.is_empty():
					stepped.emit(contact.position,smoothstep(.70,tuning.run_speed,speed))
			planted[i] = stance
			if stance:
				var portion := phase/duty
				var slide := foot_anchors[i]-point
				slide.y = 0.0
				# Keep the middle of stance planted. Release progressively as the work
				# transfers to the toes, and let very sharp pivots take a fresh step.
				var grip := smoothstep(.015,.11,portion)*(1.0-smoothstep(.85,1.0,portion))
				grip *= tuning.foot_plant_strength*smoothstep(stance_hold,.78 if biped_contact else .97,speed)*(1.0-smoothstep(2.4,8.0,absf(turn_speed))*.79)
				support_weight = grip
				correction += slide.limit_length(lerpf(.24,.36,mix))*grip
		else:
			planted[i] = false
		if heel_supported and i==support:
			var point := rig.to_global(rig.get_bone_global_pose(ankles[i]).origin)
			var now := Vector2i(combat.strike_id,impact_index)
			if support_impact!=now:
				support_impact = now
				support_point = point
				support_ankle = i
			var near_floor := 1.0-smoothstep(.145,.235,point.y-global_position.y)
			correction += ((support_point-point)*Vector3(1,0,1)).limit_length(.13)*attack_grip*near_floor
		elif heel_supported and i==carried_support:
			var point := rig.to_global(rig.get_bone_global_pose(ankles[i]).origin)
			var near_floor := 1.0-smoothstep(.14,.20,point.y-global_position.y)
			correction += ((carried_point-point)*Vector3(1,0,1)).limit_length(.085)*carried_grip*near_floor
		var local_target := rig_inverse*correction
		var ease := lerpf(1.0-exp(-30.0*delta),1.0,smoothstep(.35,.91,support_weight))
		graph.pose.feet[i] = graph.pose.feet[i].lerp(local_target,ease)
		graph.pose.foot_tilts[i] = graph.pose.foot_tilts[i].slerp(tilt,ease)

func aim_claws_in_stride(speed: float) -> void:
	if claws.state!=ClawRig.State.EXTENDED or combat.committed():
		return
	var label := String(graph.current)
	if not label.is_empty() and not (label.begins_with("walk_") or label.begins_with("run_") or label.begins_with("jump_")):
		return
	var moving := smoothstep(.44,1.55,speed)
	if moving<.001:
		return
	for i in 2:
		var side := 1.0 if i==0 else -1.0
		var cycle := fposmod(graph.feral_phase+HAND_PHASE[i],1.0)
		var hand_contact := (1.0-smoothstep(.23,.41,cycle))*float(graph.feral_long_bound)
		var plant := smoothstep(.32,.89,graph.quad_mix)*hand_contact
		var stride_axis := Vector3(side*.22,-.86,.46).normalized()
		var plant_axis := Vector3(side*.14,-.07,.98).normalized()
		var axis := stride_axis.slerp(plant_axis,plant)
		graph.pose.align_axis(palms[i],axis,moving*lerpf(.29,.80,plant))

func update_sprint(delta: float, command: Vector3, running: bool, grounded: bool, interrupted: bool) -> void:
	sprint_recover = maxf(0.0,sprint_recover-delta)
	var eligible := tuning.auto_quad and running and command.length()>.83
	var actual := get_real_velocity()*Vector3(1,0,1)
	var forward := actual.dot(global_basis.z)
	var heading := command.normalized().dot(global_basis.z)
	var ground_stride := grounded and not airborne and takeoff<0
	var stalled := ground_stride and not interrupted and forward<tuning.quad_exit_speed
	if not eligible or heading<.58 or (quad_active and stalled):
		if quad_active:
			quad_active = false
			graph.four_contact(false,interrupted or not grounded)
			sprint_recover = .19
			if ground_stride and not interrupted and (graph.current==&"" or graph.current==&"bipedal_to_feral_transition"):
				graph.play(&"feral_sprint_stop" if command.length()<.32 else &"feral_to_bipedal_run",.065,.11)
		sprint_charge = 0.0
		return
	if quad_active:
		return
	if not ground_stride:
		return
	if interrupted or forward<tuning.quad_entry_speed or heading<.89 or sprint_recover>0.0:
		sprint_charge = 0.0
		return
	sprint_charge += delta
	var step := fposmod(graph.gait_phase,.5)
	if graph.current==&"" and sprint_charge>=tuning.quad_confirmation and (step<.16 or sprint_charge>tuning.quad_confirmation+.14):
		quad_active = true
		graph.four_contact(true)
		graph.play(&"bipedal_to_feral_transition",.08,.105)

func gait_allows_hand_plant() -> bool:
	return graph.current==&"" or (graph.current==&"feral_jump_landing" and graph.upper_only)

func plant_sprinting_hands() -> void:
	var rig := graph.skeleton
	for i in 2:
		var cycle := fposmod(graph.feral_phase+HAND_PHASE[i],1.0)
		var wrist := rig.get_bone_global_pose(palms[i])
		var palm := rig.to_global(wrist*Vector3(0,.075,0))
		# A rising surface can meet a hand during the short stride too.
		var uphill := get_floor_normal().dot(global_basis.z)<-.17
		var early := uphill and cycle>.88
		var on_ground := (graph.feral_long_bound or uphill) and (cycle<FERAL_HAND_DUTY or early) and palm.y-global_position.y<(.40 if uphill else .23)
		if on_ground:
			palm_ray.from = palm+Vector3.UP*.18
			palm_ray.to = palm-Vector3.UP*(.33 if uphill else .28)
			var contact := get_world_3d().direct_space_state.intersect_ray(palm_ray)
			if not contact.is_empty():
				if not hand_planted[i]:
					hand_anchor[i] = contact.position
					stepped.emit(contact.position,.78)
				var plant_phase := cycle-1.0 if early else cycle
				var weight := smoothstep(-.12 if uphill else .015,.065,plant_phase)
				weight *= (1.0-smoothstep(.223,FERAL_HAND_DUTY,plant_phase))*smoothstep(.38,.84,graph.quad_mix)
				var target := hand_anchor[i]+Vector3(contact.normal)*.048
				var slide := (target-palm).limit_length(.16)*weight
				if slide.length_squared()>.000012:
					var side := "L" if i==0 else "R"
					graph.pose.solve_limb(graph.pose.joints["UpperArm_"+side],
						graph.pose.joints["Forearm_"+side],palms[i],
						wrist.origin+rig.global_basis.inverse()*slide,Vector3.RIGHT if i==0 else Vector3.LEFT)
			else:
				on_ground = false
		hand_planted[i] = on_ground

func set_camera_visibility(visible_from_camera: bool) -> void:
	visual.visible = visible_from_camera
	claws.visible = visible_from_camera

func reset_at(point: Vector3) -> void:
	position = point
	sprint_charge = 0.0
	sprint_recover = 0.0
	quad_active = false
	air_pace = 0.0
	air_feral = false
	hand_planted.fill(false)
	health = 100.0
	defeat_input_cleared = false
	defeat_clip = &"fall_back"
	last_hit = -1
	condition.reset()
	set_meta(&"unavailable",false)
	rotation.y = 0
	velocity = Vector3.ZERO
	ground_memory = 0
	jump_window = 0
	takeoff = -1
	airborne = false
	falling_clip = false
	was_moving = false
	pivot_pending = false
	idle_guard = 0
	last_planar = Vector3.ZERO
	planted.fill(false)
	turn_speed = 0.0
	support_impact = Vector2i(-1,-1)
	support_ankle = -1
	graph.pose.reset()
	graph.clear()
	graph.speed_blend = 0
	claws.reset()
	combat.reset()
