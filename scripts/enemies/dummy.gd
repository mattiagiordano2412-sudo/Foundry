class_name SandboxDummy
extends CharacterBody3D

signal landed(point: Vector3)
signal neutralized(enemy: SandboxDummy)
enum State { IDLE, HIT_REACTION, STAGGER, RAGDOLL, GETTING_UP, DEFEATED }
const MODEL: PackedScene = preload("res://assets/characters/enemy.glb")
var identity := 0
var impact_hold := 0.0
var flash_remaining := 0.0
static var impact_flash_material: StandardMaterial3D
var health := 100.0
var state := State.IDLE
var infinite := false
var physical := true
var can_recover := true
var last_strike := -1
var graph := MotionGraph.new()
var ragdoll := PhysicalPuppet.new()
var hurtboxes: Array[Area3D] = []
var hurt_bones: Array[int] = []
var ankles: Array[int] = []
var support_foot := 0
var support_anchor := Vector3.ZERO
var step_direction := Vector3.ZERO
var step_load := 0.0
var balance := 1.0
var last_contact_zone: StringName
var collider: CollisionShape3D
var elapsed := 0.0
var queued_impulse := Vector3.ZERO
var queued_contact := Vector3.ZERO
var did_land := false
var origin_point := Vector3.ZERO
var origin_heading := PI
var low_power := false
var profile: EnemyProfile
var world: EnemyWorld
var brain: EnemyBrain
var visual: Node3D
var condition := LocalCondition.new()
var protector := ProtectivePose.new()
var harm := HurtboxRig.new()
var max_health := 100.0
var scripted_collapse := false
var trip_timer := 0.0

func attack_telegraph() -> bool:
	return brain!=null and state==State.IDLE and brain.combat.threatening()


func setup(id_number: int, reduced := false, setup_profile: EnemyProfile = null, environment: EnemyWorld = null, team: StringName = &"") -> void:
	process_physics_priority = -2
	identity = id_number
	profile = setup_profile if setup_profile!=null else EnemyProfile.make(&"training")
	world = environment
	var faction := profile.faction if team==&"" else team
	set_meta(&"faction",faction)
	max_health = profile.health
	health = max_health
	low_power = reduced
	origin_point = position
	origin_heading = rotation.y
	collision_layer = 2
	collision_mask = 1 | 2
	floor_snap_length = 0.24
	collider = CollisionShape3D.new()
	var hull := CapsuleShape3D.new()
	hull.radius = 0.275*profile.size*profile.width
	hull.height = 1.69*profile.size
	collider.shape = hull
	collider.position.y = .855*profile.size
	add_child(collider)
	visual = MODEL.instantiate() as Node3D
	visual.scale = Vector3.ONE*profile.size
	add_child(visual)
	if profile.key!=&"training" or team!=&"":
		apply_look(faction)
	add_child(graph)
	graph.setup(visual,false,profile.key!=&"training",profile.style)
	if profile.is_task_force():
		TaskForceGear.equip(graph.skeleton, profile.key)
	for name in [&"Foot_L",&"Foot_R"]:
		ankles.append(graph.skeleton.find_bone(name))
	graph.variation_seed = identity
	graph.tick(float(identity % 13) * 0.173)
	add_child(ragdoll)
	ragdoll.setup(graph.skeleton)
	ragdoll.mass_multiplier = profile.mass
	add_child(harm)
	harm.setup(self,graph.skeleton,4,profile.size,profile.width)
	hurtboxes = harm.areas
	hurt_bones = harm.bones
	protector.configure(graph.pose)
	if world!=null:
		world.enemies.append(self)
		if profile.key!=&"training":
			brain = EnemyBrain.new()
			brain.setup(self,world,profile,graph,hurtboxes,identity)

func apply_look(faction: StringName) -> void:
	var color := profile.color
	if faction==&"red" or faction==&"blue":
		color = color.lerp(Color("#cc674e") if faction==&"red" else Color("#5896bf"),.74)
	var rubber := StandardMaterial3D.new()
	rubber.albedo_color = color
	rubber.roughness = .62
	for instance in visual.find_children("*","MeshInstance3D",true,false):
		var mesh_instance := instance as MeshInstance3D
		for surface in mesh_instance.mesh.get_surface_count():
			var material := mesh_instance.mesh.surface_get_material(surface)
			if material!=null and "Oxide" in material.resource_name:
				mesh_instance.set_surface_override_material(surface,rubber)

func sync_hurtboxes() -> void:
	harm.sync_pose()

func receive_hit(damage: float, impulse: Vector3, contact: Vector3, strike: int, zone: StringName = &"",
		kind: StringName = &"fist", source: CharacterBody3D = null, hit_tuning: SandboxTuning = null) -> bool:
	if health<=0.0 or state in [State.DEFEATED,State.RAGDOLL,State.GETTING_UP] or strike == last_strike:
		return false
	last_strike = strike
	last_contact_zone = zone
	var region := BodyRegions.region(zone)
	if brain!=null and brain.combat.defending() and kind!=&"pulse":
		var facing_source := global_basis.z.dot(EnemyNavigation.planar(-impulse).normalized())>.45
		if facing_source:
			if brain.combat.action==&"dodge":
				return false
			impulse *= .38
			damage *= .30
			world.sound(&"block",contact,3.8,self)
			graph.pose.impulse(global_basis.inverse()*impulse,Vector3.UP*.14)
			if not infinite:
				health = maxf(1,health-damage)
			condition.register(zone,contact,impulse,&"blocked",source,state,graph.current,impulse.length())
			return true
	condition.register(zone,contact,impulse,kind,source,state,graph.current,impulse.length())
	if protector.amount>.19:
		graph.pose.capture_transition(.105)
	protector.start(region,to_local(contact))
	if brain!=null:
		brain.on_impact(impulse,source,contact,kind)
	var was_alive := health > 0.0
	if not infinite:
		health = maxf(0, health-damage)
	var local := global_basis.inverse() * impulse
	var strength := impulse.length()/sqrt(profile.mass)
	var high_contact := region==&"head" or contact.y-global_position.y>1.31*profile.size
	var low_contact := String(region).begins_with("leg")
	if physical:
		var load := maxf(0.0,strength-1.6)*(.25 if low_contact else (.23 if high_contact else .16))
		balance = maxf(0,balance-load)
	if physical:
		var offset := global_basis.inverse() * (contact-global_position-Vector3.UP*.94*profile.size)
		graph.pose.impulse(local/sqrt(profile.mass),offset.limit_length(.42))
	var clip: StringName = &"hit_react_light"
	if strength >= 3.80 or (high_contact and strength>3.18):
		clip = &"hit_react_heavy"
	elif absf(local.x) > absf(local.z)*0.46:
		clip = &"hit_react_right" if local.x > 0 else &"hit_react_left"
	elif low_contact or strength>=3.0:
		clip = &"hit_react_medium"
	elif strength > 2.35:
		clip = &"hit_react_front" if local.z < 0 else &"hit_react_back"
	# High-force and off-axis hits keep their directional pose. Regional
	# variations take over lighter contacts, where they read more clearly.
	if zone!=&"" and strength<3.35 and absf(local.x)<=absf(local.z)*.46 and graph.player.has_animation(BodyRegions.reaction(region)):
		clip = BodyRegions.reaction(region)
	elapsed = 0.0
	if physical and (strength > 4.05 or health <= 0 or (balance<.13 and strength>2.65)):
		state = State.STAGGER
		queued_impulse = impulse+Vector3.UP*(.20 if high_contact else 0.0)
		queued_contact = contact
		var tip := &"ragdoll_transition"
		if brain!=null:
			tip = &"npc_fall_sideways" if absf(local.x)>absf(local.z)*.73 else (&"npc_fall_backward" if local.z<0 else &"npc_fall_forward")
			brain.physical_notice(&"knocked_down")
		graph.play(tip,0.045,0.065)
		if hit_tuning!=null:
			velocity = (impulse*Vector3(1,.24,1)/sqrt(profile.mass)).limit_length(4.4)*.51*hit_tuning.knockback_scale
			queued_impulse *= hit_tuning.knockback_scale
	else:
		state = State.HIT_REACTION
		if brain!=null:
			brain.physical_notice(&"hurt" if condition.stability>.42 else &"stagger")
		if physical:
			velocity += (impulse*(.54 if low_contact else .45)).limit_length(2.1)*(hit_tuning.knockback_scale if hit_tuning!=null else 1.0)
			begin_brace(local)
		graph.play(clip,0.035,0.14)
	if physical and hit_tuning!=null:
		# play() restores the authored pose. Apply recoil afterwards so the
		# first pose visible during hitstop is already reacting to the contact.
		var horizontal_kick := Vector3(local.z,0,-local.x).normalized()
		var snap := lerpf(.034,.12,smoothstep(1.55,4.6,strength))*hit_tuning.reaction_snap
		graph.pose.recoil = (graph.pose.recoil+graph.pose.recoil_velocity*.048+horizontal_kick*snap).limit_length(.23)
		graph.pose.apply(0.0)
		sync_hurtboxes()
	if hit_tuning!=null and hit_tuning.effects and not hit_tuning.low_power and hit_tuning.hit_flash_time>0:
		show_impact_flash(hit_tuning.hit_flash_time)
	if was_alive and health <= 0.0:
		neutralized.emit(self)
	return true

func show_impact_flash(duration: float) -> void:
	if impact_flash_material==null:
		impact_flash_material = StandardMaterial3D.new()
		impact_flash_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		impact_flash_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		impact_flash_material.albedo_color = Color(.84,.92,1.0,.22)
	for mesh in visual.find_children("*","MeshInstance3D",true,false):
		mesh.material_overlay = impact_flash_material
	flash_remaining = duration

func _physics_process(delta: float) -> void:
	if flash_remaining>0:
		flash_remaining = maxf(0.0,flash_remaining-delta)
		if flash_remaining==0:
			for mesh in visual.find_children("*","MeshInstance3D",true,false):
				mesh.material_overlay = null
	if impact_hold>0.00001:
		impact_hold = maxf(0.0,impact_hold-delta)
		return
	if graph.tree == null:
		return
	var pace := world.actor_time_scale if world != null else 1.0
	delta *= pace
	condition.tick(delta)
	elapsed += delta
	trip_timer = maxf(0,trip_timer-delta)
	if state==State.IDLE:
		balance = move_toward(balance,1.0,delta*.48)
	if ragdoll.running:
		ragdoll.clamp_velocities()
		var hips := ragdoll.bodies[0]
		if not did_land and elapsed > .25 and hips.global_position.y-global_position.y < .34*profile.size:
			did_land = true
			landed.emit(hips.global_position)
			if world!=null:
				world.sound(&"fall",hips.global_position,6.6,self)
		if state == State.RAGDOLL and can_recover and elapsed > 1.15 and (hips.linear_velocity.length_squared() < .18 or elapsed > 3.0):
			try_stand()
		return
	if state == State.DEFEATED:
		return
	if not is_on_floor():
		velocity.y -= 19.0*delta
	var desired := Vector3.ZERO
	var can_act := state==State.IDLE and not scripted_collapse
	if brain!=null and can_act:
		desired = brain.tick(delta)
		if world.enabled and world.difficulty>0:
			var heading := atan2(brain.facing.x,brain.facing.z)
			rotation.y = rotate_toward(rotation.y,heading,delta*(4.4 if profile.style==&"brute" else 7.4))
	var traction := 8.0/sqrt(profile.mass) if desired.length_squared()>.04 else 10.0
	velocity.x = move_toward(velocity.x,desired.x,traction*delta)
	velocity.z = move_toward(velocity.z,desired.z,traction*delta)
	var incoming_motion := EnemyNavigation.planar(velocity)
	velocity *= pace
	move_and_slide()
	velocity /= pace
	if brain!=null and can_act and physical and trip_timer<=0.0 and incoming_motion.length_squared()>4.5:
		check_bump(incoming_motion)
	var planar_speed := EnemyNavigation.planar(get_real_velocity()).length()
	if brain!=null and can_act and planar_speed>2.0 and trip_timer<=0.0 and (Engine.get_physics_frames()+identity)%10==0:
		check_trip(planar_speed)
	if state == State.GETTING_UP:
		graph.pose.recovery_mix = smoothstep(0.0,0.28,elapsed)
		if elapsed>graph.duration-.015:
			graph.pose.recovery.clear()
			state = State.IDLE
			set_meta(&"unavailable",false)
			if brain!=null:
				brain.set_state(&"idle","Rialzata completata")
			set_hurt(true)
	elif state == State.HIT_REACTION and graph.action_time >= graph.duration:
		if scripted_collapse:
			if elapsed>1.78:
				scripted_collapse = false
				if health>0.0:
					state = State.GETTING_UP
					elapsed = 0.0
					graph.play(&"npc_get_up_slow",.16,.22)
		else:
			state = State.IDLE if health > 0.0 else State.DEFEATED
		if health<=0.0:
			state = State.DEFEATED
			set_meta(&"unavailable",true)
			set_hurt(false)
	var increment := delta
	var distant := world!=null and global_position.distance_squared_to(world.hero.global_position)>256.0
	if (low_power or distant) and state == State.IDLE and (brain==null or not brain.combat.busy()):
		if (Engine.get_physics_frames()+identity)%2 == 0:
			increment = 0.0
		else:
			increment *= 2.0
	if increment > 0:
		var local_speed := global_basis.inverse()*velocity
		var brace := Vector3(clampf(local_speed.z*.10,-.18,.18),0,clampf(-local_speed.x*.13,-.17,.17))
		if brain!=null:
			brain.assign_gait()
			graph.tick(increment,planar_speed,profile.speed*.62,profile.speed*1.23,brain.guard())
		else:
			graph.tick(increment)
		graph.pose.drive(increment,brace,Vector3.ZERO)
		graph.pose.apply(increment)
		if state==State.HIT_REACTION:
			brace_feet()
		elif brain!=null and state==State.IDLE:
			brain.stride(increment,ankles,planar_speed)
		var protecting := physical and condition.guard_time>.0 and state in [State.IDLE,State.HIT_REACTION] and not scripted_collapse
		if brain!=null:
			protecting = protecting and not brain.combat.busy() and brain.state not in [&"surrender",&"panic"]
		var severity := float(condition.last.get("force",0.0))
		var gesture := lerpf(.55,.92,smoothstep(1.1,3.35,severity))*smoothstep(0,.27,condition.guard_time)
		protector.apply(increment,protecting,gesture,global_basis.z)
		sync_hurtboxes()
	if brain!=null:
		brain.combat.after_pose(delta,state==State.IDLE and world.enabled,not scripted_collapse)
	if state == State.STAGGER and elapsed > (.20 if brain!=null else .1):
		start_fall()

func check_bump(motion: Vector3) -> void:
	for i in get_slide_collision_count():
		var contact := get_slide_collision(i)
		var other := contact.get_collider() as SandboxDummy
		if other==null or not other.physical or other.trip_timer>0.0 or other.state!=State.IDLE:
			continue
		var shared := EnemyNavigation.planar(other.velocity)
		var impact := (motion-shared).dot(-contact.get_normal())
		if impact<2.10 or (brain!=null and brain.combat.action==&"attack"):
			continue
		trip_timer = 1.4
		other.trip_timer = 1.4
		other.receive_hit(0.0,motion.normalized()*(1.55+minf(impact,3)*.40),
			contact.get_position(),world.next_event(),&"Pelvis",&"collision")
		break

func check_trip(speed: float) -> void:
	for other in world.enemies:
		if other==self or not other.ragdoll.running:
			continue
		var point: Vector3 = other.ragdoll.bodies[0].global_position
		var offset := EnemyNavigation.planar(point-global_position)
		if offset.length_squared()<.53 and global_basis.z.dot(offset.normalized())>.27:
			trip_timer = 2.4
			receive_hit(0.0,global_basis.z*(2.2+speed*.28),global_position+Vector3.UP*.38,
				world.next_event(),&"Shin_L",&"collision")
			graph.play(&"npc_stumble",.065,.16)
			break

func begin_brace(local_impulse: Vector3) -> void:
	support_foot = int(local_impulse.x > 0) if absf(local_impulse.x)>.7 else identity%2
	var rig := graph.skeleton
	support_anchor = rig.to_global(rig.get_bone_global_pose(ankles[support_foot]).origin)
	step_direction = Vector3(local_impulse.x,0,local_impulse.z).normalized()
	step_load = smoothstep(1.75,4.0,local_impulse.length())

func brace_feet() -> void:
	graph.pose.feet.fill(Vector3.ZERO)
	if state != State.HIT_REACTION or not physical or not is_on_floor():
		return
	var phase := elapsed/maxf(.16,graph.duration)
	var rig := graph.skeleton
	var point := rig.to_global(rig.get_bone_global_pose(ankles[support_foot]).origin)
	var stay := (support_anchor-point)*Vector3(1,0,1)
	var grip := smoothstep(.01,.18,phase)*(1.0-smoothstep(.42,.82,phase))
	graph.pose.feet[support_foot] = rig.global_basis.inverse()*stay.limit_length(.14)*grip
	var step := smoothstep(.14,.66,phase)*(1.0-smoothstep(.71,.99,phase))
	var lift := sin(PI*smoothstep(.13,.66,phase))*.048
	graph.pose.feet[1-support_foot] = (step_direction*(.072*step)+Vector3.UP*lift)*step_load
	graph.pose.place_feet()


func set_hurt(enabled: bool) -> void:
	harm.set_enabled(enabled)

func start_fall() -> void:
	if world!=null and not world.ragdoll_budget():
		state = State.HIT_REACTION
		scripted_collapse = true
		elapsed = 0.0
		graph.play(&"npc_collapse",.11,.15)
		if brain!=null:
			brain.physical_notice(&"knocked_down")
		return
	if brain!=null:
		brain.physical_notice(&"ragdoll" if health>0 else &"defeated")
	set_meta(&"unavailable",true)
	state = State.RAGDOLL if health > 0.0 else State.DEFEATED
	elapsed = 0.0
	did_land = false
	collision_layer = 0
	collision_mask = 0
	collider.disabled = true
	set_hurt(false)
	graph.tree.active = false
	ragdoll.start(velocity,queued_impulse,queued_contact)

func try_stand() -> void:
	var poses := ragdoll.bone_world()
	var rig := graph.skeleton
	var hips := poses[rig.find_bone(&"Pelvis")]
	var chest_index := rig.find_bone(&"Chest")
	var sternum := poses[chest_index]
	var local_front := rig.get_bone_global_rest(chest_index).basis.inverse()*Vector3.BACK
	var face_direction := sternum.basis*local_front
	var upper := (sternum.origin-hips.origin)
	var ahead := Vector3(upper.x,0,upper.z).normalized()
	var back := face_direction.y > 0.0
	var candidate := stand_location(hips.origin,ahead)
	if not candidate.is_finite():
		return
	ragdoll.stop()
	graph.pose.reset()
	global_position = candidate
	if ahead.length_squared() > 0.1:
		rotation.y = atan2(ahead.x,ahead.z) + (PI if back else 0.0)
	graph.pose.recovery.clear()
	for i in poses.size():
		var parent := rig.get_bone_parent(i)
		var reference := poses[parent] if parent >= 0 else rig.global_transform
		graph.pose.recovery.append(reference.affine_inverse()*poses[i])
	collider.disabled = false
	collision_layer = 2
	collision_mask = 1 | 2
	velocity = Vector3.ZERO
	state = State.GETTING_UP
	balance = .78
	elapsed = 0
	graph.pose.recovery_mix = 0.0
	graph.tree.active = true
	graph.clear()
	var recovery := &"get_up_back" if back else &"get_up_front"
	if brain!=null:
		brain.physical_notice(&"get_up")
		recovery = &"npc_get_up_slow" if condition.move_capacity<.64 and not back else (&"npc_get_up_back" if back else &"npc_get_up_front")
	graph.play(recovery,0.0,0.18)
	# The simulator is already off. Hold the sampled world pose on this same frame.
	graph.pose.apply(0.0)

func stand_location(hips: Vector3, direction: Vector3) -> Vector3:
	var space := get_world_3d().direct_space_state
	var check := PhysicsShapeQueryParameters3D.new()
	check.shape = collider.shape
	check.collision_mask = 1 | 2
	check.exclude = [get_rid()]
	var ray := PhysicsRayQueryParameters3D.create(Vector3.ZERO,Vector3.DOWN,1)
	var forward := direction if direction.length_squared()>.1 else global_basis.z
	for i in 9:
		var offset := Vector3.ZERO if i==0 else forward.rotated(Vector3.UP,(i-1)*TAU/8.0)*.39*profile.size
		ray.from = hips+offset+Vector3.UP*.35
		ray.to = ray.from-Vector3.UP*1.8
		var floor := space.intersect_ray(ray)
		if floor.is_empty() or floor.normal.y<.72:
			continue
		var candidate: Vector3 = floor.position+Vector3.UP*.014
		check.transform.origin = candidate+Vector3.UP*(.88*profile.size)
		if space.intersect_shape(check,1).is_empty():
			return candidate
	return Vector3.INF

func restore() -> void:
	health = max_health
	balance = 1.0
	condition.reset()
	if ragdoll.running:
		state = State.RAGDOLL
	elif state == State.DEFEATED:
		state = State.IDLE
		set_meta(&"unavailable",false)
		set_hurt(true)
