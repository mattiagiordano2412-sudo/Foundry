extends CharacterBody3D

const Appearance := preload("res://scripts/civilians/appearance.gd")
const ReactionMotion := preload("res://scripts/civilians/reaction_motion.gd")
const Counter := preload("res://scripts/civilians/counter.gd")
const LAYER := 32
const PRIORITY := {&"following":1,&"blocking":2,&"bump":3,&"horn":3,&"near_car":4,&"crash":4,
	&"pursued":5,&"claws":5,&"swing":6,&"assault":7,&"fatal":8,&"collision":8,&"struck":9,&"incoming_car":10,&"alarm":5,&"warn":9,&"retreat":9,
	&"rush":3,&"hard_landing":4,&"prop_impact":7,&"rage":7,&"friendly":1}
const MOVING := [&"yield",&"back_off",&"flee",&"dive"]

signal reacted(id: int, kind: StringName, response: StringName, direct: bool)

var identity: Dictionary
var way := PackedVector3Array()
var harm := HurtboxRig.new()
var health := 76.0
var world: EnemyWorld
var counter := Counter.new()
var aggressor: SandboxHero
var confrontation_center := Vector3.ZERO
var patience := 0.0
var unseen := 0.0
var aggressor_visible := false
var counter_wait := 0.0
var counter_attempts := 0
var last_provoked := -30.0
var provocations := 0
var help_announced := false
var notice_label: Label3D
var last_strike := -1
var vehicle_lock := 0.0
var follow_time := 0.0
var friendly_time := 0.0
var escape_trail := PackedVector3Array()
var returning := false
var replan := 0.0
var hurt_time := 0.0
var hurt_clip := &""
var fall_back := false
var fall_time := 0.0
var hop := false
var down_heading := Vector3.ZERO
var appearance := Appearance.new()
var direction := 1
var next := 1
var waiting := 0.0
var age := 0.0
var hold := 0.0
var thinking := 0.0
var cooldown := 0.0
var reaction := &""
var reaction_started := 0.0
var reaction_motion := 0
var reaction_count := 0
var pending := &""
var stimulus := &""
var visible_source := false
var focus := Vector3.ZERO
var aside := Vector3.ZERO
var separation := Vector3.ZERO
var stalled := 0.0
var pace := 0.0
var look_angle := 0.0
var render_elapsed := 0.0
var reduced := false
var crossing_wait := false

func setup(profile: Dictionary, route: PackedVector3Array, record: Dictionary) -> void:
	identity = profile
	name = "Civilian_%03d" % int(profile.id)
	way = route
	collision_layer = LAYER
	collision_mask = 1 | 2
	floor_snap_length = .30
	safe_margin = .015
	floor_max_angle = deg_to_rad(49.0)
	var capsule := CapsuleShape3D.new()
	capsule.height = float(profile.height)*.91
	capsule.radius = .23+float(int(profile.frame)%3)*.016
	var solid := CollisionShape3D.new()
	solid.shape = capsule
	solid.position.y = capsule.height*.50
	add_child(solid)
	add_child(appearance)
	appearance.fit(identity)
	appearance.gait = float(profile.id)*.69
	var step := int(record.get("next",1))
	next = clampi(step,0,way.size()-1)
	direction = int(record.get("direction",1))
	waiting = float(record.get("wait",float(profile.id%5)*.51))
	var start := clampi(next-direction,0,way.size()-1)
	position = record.get("position",way[start]+Vector3.UP*.035)
	health = float(record.get("health",76.0))
	var towards := way[next]-position
	rotation.y = atan2(towards.x,towards.z) if towards.length_squared()>.01 else float(profile.id)*.57

func _ready() -> void:
	add_child(harm)
	var width := .93+float(identity.frame)*.019
	harm.setup(self,appearance.skeleton,HitSweep.CIVILIAN_HURTBOX,appearance.scale.y,width,1.0,
		[&"Head",&"Chest",&"Pelvis",&"Thigh_L",&"Thigh_R"])

func _exit_tree() -> void:
	cancel_counter()

func remember() -> Dictionary:
	# Restart interrupted walks at their last connected point on re-entry.
	var saved := escape_trail[0] if not escape_trail.is_empty() else position
	return {"position":saved,"next":next,"direction":direction,"wait":waiting,"defeated":health<=0.0,"health":health,
		"route_ward":int(identity.get("visit_ward",identity.ward)),"visit_site":identity.get("visit_site","")}

func can_notice(kind: StringName) -> bool:
	if reaction==&"confront":
		return kind in [&"incoming_car",&"fatal",&"collision",&"rage"]
	return health>0.0 and (maxf(cooldown,maxf(thinking,hold))<=0.0 or int(PRIORITY.get(kind,0))>int(PRIORITY.get(stimulus,0)))

func notify(kind: StringName, point: Vector3, direct: bool, path_away := Vector3.ZERO) -> void:
	if not can_notice(kind):
		return
	if reaction==&"confront":
		aggressor = null
		cancel_counter()
		reaction = &""
	var temper: int = identity.temper
	var response := &""
	match kind:
		&"following": response = &"glance"
		&"blocking": response = &"yield"
		&"bump": response = &"protest" if temper in [1,3,4] else &"yield"
		&"near_car": response = &"back_off" if temper!=4 else &"watch"
		&"crash",&"horn": response = (&"back_off" if temper in [0,2] else &"watch") if direct else &"listen"
		&"claws": response = &"freeze" if temper==4 else (&"back_off" if temper==3 else &"flee")
		&"swing": response = (&"flee" if temper in [0,2] else &"back_off") if direct else &"listen"
		&"assault":
			response = (&"call_help" if temper==3 else (&"flee" if temper!=4 else &"freeze")) if direct else &"listen"
		&"fatal",&"collision": response = (&"freeze" if temper==4 else &"flee") if direct else &"listen"
		&"struck":
			response = &"call_help" if temper==2 else (&"shield" if temper==4 else &"flee")
		&"pursued",&"retreat": response = &"flee"
		&"warn": response = &"warn"
		&"alarm": response = &"watch" if direct else &"listen"
		&"rush": response = &"back_off" if temper in [0,4] else &"yield"
		&"hard_landing": response = (&"duck" if temper in [0,4] else &"watch") if direct else &"listen"
		&"prop_impact": response = (&"cover_ears" if temper in [0,2,4] else &"back_off") if direct else &"listen"
		&"rage": response = &"flee" if temper in [0,1,2] else (&"shield" if temper==4 else &"back_off")
		&"friendly": response = &"greet"
		&"incoming_car": response = &"dive"
	if response==&"":
		return
	stimulus = kind
	visible_source = direct
	focus = point
	if response in MOVING:
		set_escape(path_away)
	elif response in [&"freeze",&"call_help",&"shield"]:
		aside = path_away
	pending = response
	var lag: float = identity.lag
	thinking = .045 if kind in [&"incoming_car",&"struck"] else lag*(.59 if kind==&"blocking" else 1.0)

func receive_hit(damage: float, impulse: Vector3, _contact: Vector3, strike: int, _zone: StringName = &"",
		kind: StringName = &"fist", source: CharacterBody3D = null, _tuning: SandboxTuning = null) -> bool:
	if health<=0.0 or damage<=0.0 or last_strike==strike:
		return false
	last_strike = strike
	var assailant := source as SandboxHero
	var facing := global_basis.z.dot(flat(source.global_position-global_position).normalized()) if source else 0.0
	var guarded := assailant!=null and kind==&"fist" and defending() and facing>.58
	set_meta(&"guarded_last_hit",guarded)
	health = maxf(0.0,health-damage*(.48 if guarded else 1.0))
	down_heading = flat(impulse).normalized()
	hurt_time = .17 if guarded else .37
	var sideways := global_basis.x.dot(down_heading)
	# Choose the visible stagger by the direction of contact.
	if absf(sideways)>.46:
		hurt_clip = &"hit_react_right" if sideways>0.0 else &"hit_react_left"
	else:
		hurt_clip = &"hit_react_front" if facing>.08 else &"hit_react_back"
	fall_back = facing>.12
	cancel_counter()
	if health<=0.0:
		clear_notice()
		velocity = Vector3.ZERO
		collision_layer = 0
		harm.set_enabled(false)
		return true
	var origin := source.global_position if is_instance_valid(source) else global_position-down_heading
	if assailant and kind in [&"fist",&"claw"]:
		if age-last_provoked>10.0:
			provocations = 0
		last_provoked = age
		provocations += 1
		var temper: int = identity.temper
		var willing := kind==&"fist" and assailant.claws.fraction<.23 and health>=29.0
		if willing and (temper==3 or (temper==1 and provocations>=2)):
			begin_defense(assailant)
			return true
		if willing and temper==1:
			notify(&"warn",origin,true)
			return true
		if not willing and reaction==&"warn":
			end_defense(origin)
			return true
	if reaction==&"confront":
		end_defense(origin)
	else:
		notify(&"struck",origin,true)
	return true

func begin_defense(attacker: SandboxHero) -> void:
	if reaction==&"confront":
		counter_wait = maxf(counter_wait,.48)
		return
	clear_notice()
	aggressor = attacker
	confrontation_center = global_position
	if escape_trail.is_empty():
		escape_trail.append(position)
	patience = 7.2
	unseen = 0.0
	counter_attempts = 0
	counter_wait = .34+float(identity.lag)
	pending = &""
	thinking = 0.0
	hold = 0.0
	focus = attacker.global_position
	stimulus = &"struck"
	set_reaction(&"confront")
	reacted.emit(identity.id,&"struck",reaction,true)

func defending() -> bool:
	return reaction==&"confront" and not counter.active() and hurt_time<.24

func track_opponent(delta: float, visible: bool, on_foot: bool) -> void:
	patience -= delta
	aggressor_visible = visible
	unseen = 0.0 if visible else unseen+delta
	if not is_instance_valid(aggressor) or aggressor.health<=0.0 or not on_foot or unseen>1.18 or patience<=0.0 or global_position.distance_squared_to(confrontation_center)>81.0:
		end_defense(focus)
		return
	if visible:
		focus = aggressor.global_position
		if aggressor.claws.fraction>.23:
			end_defense(focus)

func end_defense(threat: Vector3) -> void:
	clear_notice()
	aggressor = null
	aggressor_visible = false
	cancel_counter()
	reaction = &""
	hold = 0.0
	cooldown = 0.0
	thinking = 0.0
	notify(&"retreat",threat,true)

func defense_step(delta: float) -> void:
	counter_wait = maxf(0.0,counter_wait-delta)
	var toward := flat(focus-global_position)
	if toward.length_squared()>.01:
		var angle := atan2(toward.x,toward.z)
		rotation.y = lerp_angle(rotation.y,angle,minf(11.0*delta,1.0))
	if counter.active():
		counter.elapsed += delta
		if counter.elapsed>=Counter.DURATION:
			cancel_counter()
			counter_wait = .95+float(identity.lag)*1.3
			if counter_attempts>=3:
				end_defense(focus)
	elif aggressor_visible and counter_wait<=0.0 and hurt_time<=0.0 and toward.length_squared()<1.03:
		if is_instance_valid(world) and world.enabled and world.attacks_enabled and not world.navigation_only \
				and world.coordinator.acquire(self,aggressor,false):
			counter.start(appearance.skeleton,int(identity.id)+counter_attempts)
			counter_attempts += 1
			reacted.emit(identity.id,&"struck",&"counter",true)

func cancel_counter() -> void:
	if counter.active():
		if is_instance_valid(world):
			world.coordinator.release(self)
		counter.cancel()

func set_escape(goal: Vector3) -> void:
	if goal==Vector3.ZERO:
		aside = goal
		return
	if escape_trail.is_empty() or escape_trail[-1].distance_squared_to(position)>.64:
		escape_trail.append(position)
	aside = goal
	stalled = 0.0

func update_fear(delta: float) -> void:
	cooldown = maxf(0.0,cooldown-delta)
	replan = maxf(0.0,replan-delta)
	if thinking>0.0:
		thinking -= delta
		if thinking<=0.0:
			set_reaction(pending)
			pending = &""
			clear_notice()
			match reaction:
				&"flee": hold = 5.0+float(identity.temper)*.34
				&"dive":
					hold = 1.12
					hop = aside!=Vector3.ZERO and flat(aside-position).length_squared()>1.4
				&"yield",&"glance": hold = 1.22
				&"freeze": hold = 1.65
				&"warn":
					hold = 2.05
					show_notice("Stai indietro!")
				&"shield": hold = .88
				&"cover_ears",&"duck": hold = .95
				&"greet": hold = 1.24
				&"call_help":
					hold = 1.25
					help_announced = false
					show_notice("Aiuto!")
				&"protest": hold = 2.12
				_: hold = 2.60
			hold += float(identity.id%5)*.12
			cooldown = hold+1.65+float(identity.temper)*.41
			reacted.emit(identity.id,stimulus,reaction,visible_source)
	if hold>0.0:
		hold -= delta
		if hold<=0.0:
			clear_notice()
			var shocked := reaction==&"freeze" and visible_source and stimulus in [&"fatal",&"collision",&"assault"]
			if shocked or reaction in [&"shield",&"call_help"]:
				pending = &"flee"
				set_escape(aside)
				thinking = .13
			else:
				reaction = &""
				returning = not escape_trail.is_empty()

func _physics_process(delta: float) -> void:
	age += delta
	vehicle_lock = maxf(0.0,vehicle_lock-delta)
	if health<=0.0:
		if fall_time<1.6:
			fall_time += delta
			if not down_heading.is_zero_approx():
				rotation.y = lerp_angle(rotation.y,atan2(down_heading.x,down_heading.z)+(PI if fall_back else 0.0),minf(delta*14.0,1.0))
			appearance.collapse(delta,fall_back)
		return
	hurt_time = maxf(0.0,hurt_time-delta)
	update_fear(delta)
	if reaction==&"confront":
		defense_step(delta)
	elif reaction==&"warn":
		var toward := flat(focus-global_position)
		rotation.y = lerp_angle(rotation.y,atan2(toward.x,toward.z),minf(delta*8.0,1.0))
	walk(delta)
	render_elapsed += delta
	if counter.active() or render_elapsed>=(.066 if reduced else .026):
		render_pose(render_elapsed)
		harm.sync_pose()
		if counter.active() and is_instance_valid(aggressor):
			counter.sample(self,aggressor,world,appearance.skeleton,render_elapsed,aggressor_visible)
		render_elapsed = 0.0

func walk(delta: float) -> void:
	var position_on_ground := global_position
	var goal := way[next]
	var moving := reaction in MOVING and aside!=Vector3.ZERO
	var routine := reaction in [&"",&"glance"]
	if routine:
		waiting = maxf(0.0,waiting-delta)
		if returning:
			goal = escape_trail[-1]
	elif moving:
		goal = aside
	var confronting := reaction==&"confront"
	if confronting:
		goal = focus
	var stride := flat(goal-position_on_ground)
	var velocity_limit := float(identity.speed)
	if moving:
		match reaction:
			&"flee": velocity_limit = maxf(3.35,velocity_limit*2.85)
			&"dive": velocity_limit = 5.2
			&"back_off": velocity_limit *= 1.38
			_: velocity_limit *= 1.19
	var still := (not routine and not moving) or (routine and not returning and (waiting>0.0 or crossing_wait))
	if confronting:
		still = not aggressor_visible or counter.active() or stride.length_squared()<.71 or stalled>.35
		velocity_limit = 1.92
		if counter.active() and aggressor_visible and counter.phase()<.41 and stride.length_squared()>.30:
			still = false
			velocity_limit = .77
	var drive := Vector3.ZERO if still or hurt_time>.15 or stride.length_squared()<.065 else stride.normalized()*velocity_limit
	if drive.length_squared()>.01 and reaction!=&"dive":
		drive = (drive+separation*.48).limit_length(velocity_limit)
	var vertical := -.2 if is_on_floor() else velocity.y-16.0*delta
	if hop:
		if is_on_floor():
			vertical = 2.45
		hop = false
	var acceleration := 31.0 if reaction==&"dive" else (16.0 if reaction==&"flee" else 8.6)
	velocity = Vector3(velocity.x,-.20,velocity.z).move_toward(drive,delta*acceleration)
	velocity.y = vertical
	move_and_slide()
	var travelled := flat(get_position_delta()).length()
	stalled = stalled+delta if drive.length_squared()>.20 and travelled<delta*.125 else 0.0
	pace = lerpf(pace,clampf(travelled/maxf(delta,.001)/1.47,0,3.8),minf(delta*8.0,1.0))
	if drive.length_squared()>.07:
		rotation.y = lerp_angle(rotation.y,atan2(drive.x,drive.z),minf(delta*8.3,1.0))
	if not routine:
		return
	if returning:
		if stride.length_squared()<.18 or stalled>1.55:
			escape_trail.remove_at(escape_trail.size()-1)
			returning = not escape_trail.is_empty()
		return
	if waiting>0.0:
		return
	if stride.length_squared()<.23 or stalled>1.55:
		var reached := stalled<=1.55
		stalled = 0.0
		if reached and next!=0 and next!=way.size()-1:
			next += direction
		else:
			var endpoint := next
			direction = -direction
			next = clampi(next+direction,0,way.size()-1)
			var rest := float(identity.get("routine_pause",3.4+float(identity.id%5)*1.25))
			if endpoint!=int(identity.get("pause_end",endpoint)):
				rest *= .38
			waiting = rest if reached else 1.3

func set_reaction(state: StringName) -> void:
	reaction = state
	reaction_started = age
	reaction_motion = ReactionMotion.select(state,int(identity.id),reaction_count)
	reaction_count += 1

func render_pose(delta: float) -> void:
	var resting := int(identity.gesture) if waiting>0.0 else ReactionMotion.Gesture.NONE
	var gesture := reaction_motion if reaction!=&"" else resting
	var source_angle := sin(age*.71+float(identity.id)*1.1)*(.35 if waiting>0.0 else .09)
	if reaction!=&"":
		var toward := flat(focus-global_position)
		if toward.length_squared()>.01:
			source_angle = clampf(angle_difference(rotation.y,atan2(toward.x,toward.z)),-1.02,1.02)
	look_angle = lerpf(look_angle,source_angle,minf(delta*5.4,1.0))
	var clip := &""
	var phase := -1.0
	if counter.active():
		clip = counter.clip
		phase = counter.phase()
	elif hurt_time>.0 and hurt_clip!=&"":
		clip = hurt_clip
		phase = clampf(1.0-hurt_time/.37,0,1)
	appearance.pose(delta,pace,gesture,look_angle,look_angle*.75 if reaction!=&"" else 0.0,age-reaction_started,clip,phase)

func show_notice(message: String) -> void:
	if not notice_label:
		notice_label = Label3D.new()
		notice_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		notice_label.font_size = 34
		notice_label.outline_size = 7
		notice_label.pixel_size = .004
		notice_label.modulate = Color("#fff1cc")
		notice_label.position.y = float(identity.height)+.26
		add_child(notice_label)
	notice_label.text = message
	notice_label.show()

func clear_notice() -> void:
	if notice_label:
		notice_label.hide()

static func flat(value: Vector3) -> Vector3:
	return Vector3(value.x,0,value.z)

