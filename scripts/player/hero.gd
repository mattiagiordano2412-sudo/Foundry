class_name SandboxHero
extends CharacterBody3D

signal stepped(point: Vector3, load: float)
signal touched_down(point: Vector3, speed: float)

const MODEL: PackedScene = preload("res://assets/characters/player.glb")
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
var harm := HurtboxRig.new()
var health := 100.0
var condition := LocalCondition.new()
var last_hit := -1
var quad_requested := false
var quad_active := false
var palms: Array[int] = []
var hand_anchor: Array[Vector3] = [Vector3.ZERO,Vector3.ZERO]
var hand_planted: Array[bool] = [false,false]

func attack_telegraph() -> bool:
	return not combat.active.is_empty() and combat.phase()<.53

func receive_hit(damage: float, impulse: Vector3, contact: Vector3, strike: int, zone: StringName,
		kind: StringName, source: CharacterBody3D) -> bool:
	if health<=0.0 or strike==last_hit:
		return false
	last_hit = strike
	health = maxf(0,health-damage)
	condition.register(zone,contact,impulse,kind,source,0,graph.current,impulse.length())
	var local := global_basis.inverse()*impulse
	graph.pose.impulse(local,(to_local(contact)-Vector3.UP*.94).limit_length(.43))
	if health<=0.0:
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
	harm.setup(self,graph.skeleton,16)
	foot_ray.collision_mask = 1

func on_claw_motion(clip: StringName) -> void:
	graph.play(clip,.065,.09,String(clip).ends_with("_moving"))
	idle_guard = maxf(idle_guard,1.30)

func _physics_process(delta: float) -> void:
	if controls == null:
		return
	condition.tick(delta)
	var command := controls.move_vector()
	var running := controls.running()
	var grounded := is_on_floor()
	if controls.take(&"quad"):
		quad_requested = not quad_requested
	var next_quad := (quad_requested and running and command.length()>.45 and grounded and
		not combat.committed() and not airborne and takeoff<0 and jump_window<=0 and claws.stable())
	if next_quad!=quad_active:
		change_quad(next_quad)
	var wanted_speed := 5.85 if quad_active else (tuning.run_speed if running else tuning.walk_speed)
	var local := Vector3(-command.x,0,-command.y)
	var desired := local.rotated(Vector3.UP,camera_yaw)*wanted_speed
	ground_memory = tuning.coyote_time if grounded else maxf(0,ground_memory-delta)
	if controls.take(&"jump"):
		jump_window = tuning.jump_buffer
	if controls.take(&"claws"):
		claws.request()
		combat.request_mode_switch()
	var attack_request := controls.consume_attack(delta,tuning.attack_hold)
	if controls.attack_started:
		controls.attack_started = false
		if grounded and command.length()<.10 and idle_guard<=0 and claws.stable() and not combat.committed():
			var prefix := "claw_" if claws.state==ClawRig.State.EXTENDED else "unarmed_"
			graph.play(StringName(prefix+"combat_enter"),.055,.085)
			idle_guard = 1.45
	if quad_active and (attack_request>0 or jump_window>0 or not claws.stable() or
		claws.wanted!=(claws.state==ClawRig.State.EXTENDED)):
		change_quad(false)
	if attack_request>0:
		combat.buffer(attack_request==2)
	var horizontal := Vector2(velocity.x,velocity.z).length()
	var stride_requested := horizontal>.55 or desired.length()>.85
	claws.tick(delta,not combat.committed() and grounded and takeoff<0,stride_requested,idle_guard>0)
	if stride_requested and not claws.stable():
		graph.preserve_stride(claws.active_clip)
	var dash := running and (horizontal>tuning.walk_speed*.92 or desired.length()>3.5)
	combat.tick_intent(delta,grounded and takeoff<0 and not airborne,not grounded and takeoff<0,dash,command.x)
	if combat.recovering and grounded and stride_requested and horizontal>.32 and String(graph.current).ends_with("_recovery"):
		# Once momentum resumes, let the legs take a real step under the
		# arm follow-through instead of sliding in the grounded recovery pose.
		graph.preserve_stride(graph.current)
	var locked := not combat.active.is_empty()
	if jump_window > 0.0 and ground_memory > 0.0 and takeoff < 0.0 and not locked and claws.stable():
		takeoff = 0.113 if grounded else 0.017
		jump_window = 0.0
		ground_memory = 0.0
		graph.play(&"jump_takeoff", 0.045, 0.065)
	jump_window = maxf(0, jump_window-delta)
	if takeoff >= 0.0:
		takeoff -= delta
		if takeoff <= 0.0:
			takeoff = -1.0
			velocity.y = sqrt(2.0*tuning.gravity*tuning.jump_height)
			airborne = true
			falling_clip = false
			ground_memory = 0.0
	if not grounded or velocity.y > 0:
		velocity.y -= tuning.gravity * delta
	var planar := Vector3(velocity.x,0,velocity.z)
	if locked:
		desired = combat.motion_velocity(planar,desired)
	var traction := (tuning.acceleration if command.length() > 0.09 else tuning.braking)
	if not grounded:
		traction *= 0.43
	planar = planar.move_toward(desired, traction*delta)
	velocity.x = planar.x
	velocity.z = planar.z
	var is_moving := desired.length() > 0.32
	var previous_heading := rotation.y
	if is_moving and not locked:
		var target := atan2(desired.x, desired.z)
		var heading := angle_difference(rotation.y, target)
		var max_turn := 9.0 if running else 12.6
		var forward_speed := maxf(0.0,planar.dot(global_basis.z))
		var turn_limit := lerpf(max_turn,max_turn*.68,smoothstep(1.0,4.7,forward_speed))
		rotation.y = rotate_toward(rotation.y,target,delta*turn_limit)
		if grounded and airborne == false and takeoff < 0.0 and claws.stable() and graph.current == &"":
			if absf(heading) > 2.05 and was_moving and not pivot_pending and planar.length() > 0.55:
				graph.play(&"pivot_180", 0.11, 0.34)
				pivot_pending = true
			elif absf(heading) > 0.97 and planar.length() < 1.25:
				graph.play(&"turn_left" if heading > 0 else &"turn_right", 0.10, 0.19)
			elif not was_moving:
				graph.play(&"run_start" if running else &"walk_start", 0.10, 0.18)
		if absf(heading) < 0.40:
			pivot_pending = false
	elif was_moving and grounded and not locked and takeoff < 0.0 and graph.current == &"":
		graph.play(&"run_stop" if planar.length() > 2.8 else &"walk_stop", 0.10, 0.20)
	was_moving = is_moving
	var raw_turn := angle_difference(previous_heading,rotation.y)/maxf(delta,.001)
	turn_speed = lerpf(turn_speed,raw_turn,1.0-exp(-20.0*delta))
	var previous_y := velocity.y
	move_and_slide()
	if not is_on_floor() and takeoff < 0.0:
		if not locked and (not airborne or (graph.current == &"jump_takeoff" and graph.action_time > 0.16)):
			graph.play(&"jump_airborne", 0.10, 0.01)
		airborne = true
		if velocity.y < -0.75 and not falling_clip and not locked:
			graph.play(&"jump_fall", 0.11, 0.01)
			falling_clip = true
	elif is_on_floor() and airborne and previous_y < 0:
		combat.land()
		graph.pose.landing(-previous_y)
		if previous_y < -2.0:
			touched_down.emit(global_position,-previous_y)
		graph.play(&"jump_land_hard" if previous_y < -5.85 else &"jump_land_soft", 0.045, 0.15)
		airborne = false
		falling_clip = false
	var actual := get_real_velocity()
	var speed := Vector2(actual.x,actual.z).length()
	var landing_recoil := String(graph.current).begins_with("jump_land_") and graph.action_time>=minf(.16,graph.duration*.44)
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
	if locked:
		idle_guard = 1.8
	elif idle_guard>0:
		idle_guard = maxf(0,idle_guard-delta)
		if idle_guard==0 and graph.current==&"" and speed<.18 and is_on_floor():
			var prefix := "claw_" if claws.state==ClawRig.State.EXTENDED else "unarmed_"
			graph.play(StringName(prefix+"combat_exit"),.09,.12)
	var animation_delta := delta if combat.paused_for <= 0.0 else 0.0
	graph.tick(animation_delta, speed, tuning.walk_speed, tuning.run_speed,
		(2 if claws.state==ClawRig.State.EXTENDED else 1) if idle_guard>0 else 0)
	graph.pose.drive(animation_delta,lean,weight)
	graph.pose.apply(animation_delta)
	terrain_follow(animation_delta,speed,not airborne and is_on_floor())
	graph.pose.place_feet()
	if quad_active and is_on_floor() and graph.current==&"" and speed>3.1:
		plant_sprinting_hands()
	else:
		hand_planted.fill(false)
	claws.sync_pose()
	combat.sample_pose()
	harm.sync_pose()

func terrain_follow(delta: float, speed: float, grounded: bool) -> void:
	var rig := graph.skeleton
	var gait_visible := graph.current==&"" or graph.upper_only or String(graph.current).begins_with("idle_")
	var mix := graph.run_mix
	var duty := lerpf(.56,.43,mix)
	var rig_inverse := rig.global_basis.inverse()
	var local_up := (rig_inverse*Vector3.UP).normalized()
	var support := -1
	var impact_index := 0
	var attack_grip := 0.0
	if grounded and combat.active.get("context","")=="ground" and combat.active.get("style","")!="spin":
		var progress := combat.phase()
		var windows: Array = combat.active.impacts
		if windows.size()>1 and progress>=(float(windows[0][2])+float(windows[1][1]))*.5:
			impact_index = 1
		var window: Array = windows[impact_index]
		var opens := float(window[1])
		var closes := float(window[2])
		if progress>=opens-.14:
			# The opposing leg receives the weight. A second strike can transfer
			# support, and the rear foot remains free to perform the authored roll.
			var hand := int(window[0]) if int(window[0])<2 else int(combat.active.hand)
			support = 1-hand
			attack_grip = smoothstep(opens-.14,opens-.03,progress)*(1.0-smoothstep(closes+.02,closes+.17,progress))
	for i in 2:
		var correction := Vector3.ZERO
		var tilt := Quaternion.IDENTITY
		if grounded:
			var phase := fposmod(graph.gait_phase+.5*i,1.0)
			var point := rig.to_global(rig.get_bone_global_pose(ankles[i]).origin)
			foot_ray.from = point + Vector3.UP*.21
			foot_ray.to = point - Vector3.UP*.45
			var contact := get_world_3d().direct_space_state.intersect_ray(foot_ray)
			if not contact.is_empty():
				var contact_weight := 1.0-smoothstep(.13,.25,point.y-global_position.y)
				correction.y = clampf(contact.position.y-global_position.y,-.16,.22)*contact_weight
				if gait_visible:
					# Retain the animated toe roll and only tilt against the ramp
					# while the foot is near its planted part of the stride.
					var stance_weight := 1.0-smoothstep(duty*.74,duty,phase) if speed>.68 else 1.0
					var normal := (rig_inverse*Vector3(contact.normal)).normalized()
					var tilt_angle := local_up.angle_to(normal)
					if tilt_angle>.01:
						tilt = Quaternion.IDENTITY.slerp(Quaternion(local_up,normal),
							contact_weight*stance_weight*minf(1.0,deg_to_rad(14.0)/tilt_angle))
			var stance := phase<duty and gait_visible and speed>.68
			if stance and not planted[i]:
				foot_anchors[i] = point
				if phase < .13 and not contact.is_empty():
					stepped.emit(contact.position,smoothstep(.70,tuning.run_speed,speed))
			planted[i] = stance
			if stance:
				var portion := phase/duty
				var slide := foot_anchors[i]-point
				slide.y = 0.0
				# Keep the middle of stance planted. Release progressively as the work
				# transfers to the toes, and let very sharp pivots take a fresh step.
				var grip := smoothstep(.02,.16,portion)*(1.0-smoothstep(.72,1.0,portion))
				grip *= 1.0-smoothstep(2.4,8.0,absf(turn_speed))*.79
				correction += slide.limit_length(.20)*grip
		else:
			planted[i] = false
		if i==support:
			var point := rig.to_global(rig.get_bone_global_pose(ankles[i]).origin)
			var now := Vector2i(combat.strike_id,impact_index)
			if support_impact!=now:
				support_impact = now
				support_point = point
			var near_floor := 1.0-smoothstep(.145,.235,point.y-global_position.y)
			correction += ((support_point-point)*Vector3(1,0,1)).limit_length(.13)*attack_grip*near_floor
		var local_target := rig_inverse*correction
		var ease := 1.0-exp(-(45.0 if planted[i] else 30.0)*delta)
		graph.pose.feet[i] = graph.pose.feet[i].lerp(local_target,ease)
		graph.pose.foot_tilts[i] = graph.pose.foot_tilts[i].slerp(tilt,ease)

func change_quad(active: bool) -> void:
	quad_active = active and graph.player.has_animation(&"hero_quadruped_sprint")
	graph.four_contact(quad_active)

func plant_sprinting_hands() -> void:
	var rig := graph.skeleton
	for i in 2:
		var cycle := fposmod(graph.gait_phase+.27+.5*i,1.0)
		var wrist := rig.get_bone_global_pose(palms[i])
		var point := rig.to_global(wrist.origin)
		var on_ground := cycle<.46 and point.y-global_position.y<.28
		if on_ground:
			if not hand_planted[i]:
				hand_anchor[i] = point
			var weight := smoothstep(.01,.08,cycle)*(1-smoothstep(.35,.46,cycle))
			var slide := ((hand_anchor[i]-point)*Vector3(1,0,1)).limit_length(.135)*weight
			if slide.length_squared()>.000012:
				graph.pose.solve_limb(graph.pose.joints["UpperArm_"+("L" if i==0 else "R")],
					graph.pose.joints["Forearm_"+("L" if i==0 else "R")],palms[i],
					wrist.origin+rig.global_basis.inverse()*slide,Vector3.RIGHT if i==0 else Vector3.LEFT)
		hand_planted[i] = on_ground

func set_camera_visibility(visible_from_camera: bool) -> void:
	visual.visible = visible_from_camera
	claws.visible = visible_from_camera

func reset_at(point: Vector3) -> void:
	position = point
	quad_requested = false
	change_quad(false)
	hand_planted.fill(false)
	health = 100.0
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
	graph.pose.reset()
	graph.clear()
	graph.speed_blend = 0
	claws.reset()
	combat.reset()
