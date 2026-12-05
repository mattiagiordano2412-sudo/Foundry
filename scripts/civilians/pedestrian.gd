extends CharacterBody3D

const Appearance := preload("res://scripts/civilians/appearance.gd")
const LAYER := 32
const PRIORITY := {&"following":1,&"blocking":2,&"bump":3,&"horn":3,&"near_car":4,&"crash":4,
	&"pursued":5,&"claws":5,&"swing":6,&"assault":7,&"fatal":8,&"collision":8,&"struck":9,&"incoming_car":10}
const FLEE := [&"flee",&"dive"]
const MOVING := [&"yield",&"back_off",&"flee",&"dive"]

signal reacted(id: int, kind: StringName, response: StringName, direct: bool)

var identity: Dictionary
var way := PackedVector3Array()
var harm := HurtboxRig.new()
var health := 76.0
var last_strike := -1
var vehicle_lock := 0.0
var follow_time := 0.0
var escape_trail := PackedVector3Array()
var returning := false
var replan := 0.0
var hurt_time := 0.0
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
	var towards := way[next]-position
	rotation.y = atan2(towards.x,towards.z) if towards.length_squared()>.01 else float(profile.id)*.57

func _ready() -> void:
	add_child(harm)
	var width := .93+float(identity.frame)*.019
	harm.setup(self,appearance.skeleton,HitSweep.CIVILIAN_HURTBOX,appearance.scale.y,width,1.0,
		[&"Head",&"Chest",&"Pelvis",&"Thigh_L",&"Thigh_R"])

func remember() -> Dictionary:
	# Restart interrupted walks at their last connected point on re-entry.
	var saved := escape_trail[0] if not escape_trail.is_empty() else position
	return {"position":saved,"next":next,"direction":direction,"wait":waiting,"defeated":health<=0.0}

func can_notice(kind: StringName) -> bool:
	return health>0.0 and (maxf(cooldown,maxf(thinking,hold))<=0.0 or int(PRIORITY.get(kind,0))>int(PRIORITY.get(stimulus,0)))

func notify(kind: StringName, point: Vector3, direct: bool, path_away := Vector3.ZERO) -> void:
	if not can_notice(kind):
		return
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
		&"assault": response = (&"flee" if temper!=4 else &"freeze") if direct else &"listen"
		&"fatal",&"collision": response = (&"freeze" if temper==4 else &"flee") if direct else &"listen"
		&"struck",&"pursued": response = &"flee"
		&"incoming_car": response = &"dive"
	if response==&"":
		return
	stimulus = kind
	visible_source = direct
	focus = point
	if response in MOVING:
		set_escape(path_away)
	elif response==&"freeze":
		aside = path_away
	pending = response
	var lag: float = identity.lag
	thinking = .045 if kind in [&"incoming_car",&"struck"] else lag*(.59 if kind==&"blocking" else 1.0)

func receive_hit(damage: float, impulse: Vector3, _contact: Vector3, strike: int, _zone: StringName = &"",
		_kind: StringName = &"fist", source: CharacterBody3D = null, _tuning: SandboxTuning = null) -> bool:
	if health<=0.0 or damage<=0.0 or last_strike==strike:
		return false
	last_strike = strike
	health = maxf(0.0,health-damage)
	down_heading = flat(impulse).normalized()
	hurt_time = .34
	if health<=0.0:
		velocity = Vector3.ZERO
		collision_layer = 0
		harm.set_enabled(false)
		return true
	var origin := source.global_position if is_instance_valid(source) else global_position-down_heading
	notify(&"struck",origin,true)
	return true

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
			reaction = pending
			pending = &""
			match reaction:
				&"flee": hold = 5.0+float(identity.temper)*.34
				&"dive":
					hold = 1.12
					hop = aside!=Vector3.ZERO and flat(aside-position).length_squared()>1.4
				&"yield",&"glance": hold = 1.22
				&"freeze": hold = 1.65
				&"protest": hold = 2.12
				_: hold = 2.60
			hold += float(identity.id%5)*.12
			cooldown = hold+1.65+float(identity.temper)*.41
			reacted.emit(identity.id,stimulus,reaction,visible_source)
	if hold>0.0:
		hold -= delta
		if hold<=0.0:
			if reaction==&"freeze" and visible_source and stimulus in [&"fatal",&"collision",&"assault"]:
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
				rotation.y = lerp_angle(rotation.y,atan2(down_heading.x,down_heading.z),minf(delta*14.0,1.0))
			appearance.collapse(delta)
		return
	hurt_time = maxf(0.0,hurt_time-delta)
	update_fear(delta)
	walk(delta)
	render_elapsed += delta
	if render_elapsed>=(.066 if reduced else .026):
		render_pose(render_elapsed)
		harm.sync_pose()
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
	var stride := flat(goal-position_on_ground)
	var velocity_limit := float(identity.speed)
	if moving:
		match reaction:
			&"flee": velocity_limit = maxf(3.35,velocity_limit*2.85)
			&"dive": velocity_limit = 5.2
			&"back_off": velocity_limit *= 1.38
			_: velocity_limit *= 1.19
	var still := (not routine and not moving) or (routine and not returning and (waiting>0.0 or crossing_wait))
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
			direction = -direction
			next = clampi(next+direction,0,way.size()-1)
			waiting = (3.4+float(identity.id%5)*1.25) if reached else 1.3

func render_pose(delta: float) -> void:
	var gesture := int(identity.gesture) if waiting>0.0 else 0
	var source_angle := 0.0
	if reaction!=&"":
		var toward := flat(focus-global_position)
		if toward.length_squared()>.01:
			source_angle = clampf(angle_difference(rotation.y,atan2(toward.x,toward.z)),-1.02,1.02)
		if reaction==&"protest":
			gesture = 7
		elif reaction in [&"listen",&"watch",&"glance"]:
			gesture = 8
		elif reaction==&"back_off":
			gesture = 9
		elif reaction==&"freeze" or hurt_time>0.0:
			gesture = 10
		elif reaction==&"dive":
			gesture = 11
		elif reaction==&"flee":
			gesture = 12
	else:
		source_angle = sin(age*.71+float(identity.id)*1.1)*(.35 if waiting>0.0 else .09)
	look_angle = lerpf(look_angle,source_angle,minf(delta*5.4,1.0))
	appearance.pose(delta,pace,gesture,look_angle,look_angle*.75 if reaction!=&"" else 0.0)

static func flat(value: Vector3) -> Vector3:
	return Vector3(value.x,0,value.z)
