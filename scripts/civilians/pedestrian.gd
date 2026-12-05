extends CharacterBody3D

const Appearance := preload("res://scripts/civilians/appearance.gd")
const LAYER := 32

signal reacted(id: int, kind: StringName, response: StringName, direct: bool)

var identity: Dictionary
var way := PackedVector3Array()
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

func remember() -> Dictionary:
	return {"position":position,"next":next,"direction":direction,"wait":waiting}

func notify(kind: StringName, point: Vector3, direct: bool, path_away := Vector3.ZERO) -> void:
	if cooldown>0.0 or thinking>0.0 or hold>0.0:
		return
	var temper: int = identity.temper
	match kind:
		&"blocking": pending = &"yield"
		&"bump": pending = &"protest" if temper in [1,3,4] else &"yield"
		&"near_car": pending = &"back_off" if temper!=4 else &"watch"
		&"crash": pending = (&"back_off" if temper in [0,2] else &"watch") if direct else &"listen"
		&"horn": pending = (&"back_off" if temper in [0,2] else &"watch") if direct else &"listen"
	if pending==&"":
		return
	stimulus = kind
	visible_source = direct
	focus = point
	aside = path_away
	thinking = float(identity.lag) * (.59 if kind==&"blocking" else 1.0)

func _physics_process(delta: float) -> void:
	age += delta
	cooldown = maxf(0.0,cooldown-delta)
	if thinking>0.0:
		thinking -= delta
		if thinking<=0.0:
			reaction = pending
			pending = &""
			hold = (1.22 if reaction==&"yield" else (2.12 if reaction==&"protest" else 2.60))+float(identity.id%5)*.12
			cooldown = hold+1.65+float(identity.temper)*.41
			reacted.emit(identity.id,stimulus,reaction,visible_source)
	if hold>0.0:
		hold -= delta
		if hold<=0.0:
			reaction = &""
	walk(delta)
	render_elapsed += delta
	if render_elapsed>=(.066 if reduced else .026):
		render_pose(render_elapsed)
		render_elapsed = 0.0

func walk(delta: float) -> void:
	var position_on_ground := global_position
	var goal := way[next]
	var moving := reaction in [&"yield",&"back_off"] and aside!=Vector3.ZERO
	if reaction==&"":
		waiting = maxf(0.0,waiting-delta)
	if moving:
		goal = aside
	var stride := flat(goal-position_on_ground)
	var velocity_limit := float(identity.speed)
	if moving:
		velocity_limit *= 1.38 if reaction==&"back_off" else 1.19
	var still := (reaction!=&"" and not moving) or reaction==&"" and (waiting>0.0 or crossing_wait)
	var drive := Vector3.ZERO if still or stride.length_squared()<.065 else stride.normalized()*velocity_limit
	if drive.length_squared()>.01 and not moving:
		drive = (drive+separation*.48).limit_length(velocity_limit)
	var vertical := -.2 if is_on_floor() else velocity.y-16.0*delta
	velocity = Vector3(velocity.x,-.20,velocity.z).move_toward(drive,delta*8.6)
	velocity.y = vertical
	move_and_slide()
	var travelled := flat(get_position_delta()).length()
	stalled = stalled+delta if drive.length_squared()>.20 and travelled<delta*.125 else 0.0
	pace = lerpf(pace,clampf(travelled/maxf(delta,.001)/1.47,0,1.35),minf(delta*8.0,1.0))
	if drive.length_squared()>.07:
		rotation.y = lerp_angle(rotation.y,atan2(drive.x,drive.z),minf(delta*6.6,1.0))
	if reaction!=&"" or waiting>0.0:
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
		elif reaction==&"listen" or reaction==&"watch":
			gesture = 8
		elif reaction==&"back_off":
			gesture = 9
	else:
		source_angle = sin(age*.71+float(identity.id)*1.1)*(.35 if waiting>0.0 else .09)
	look_angle = lerpf(look_angle,source_angle,minf(delta*5.4,1.0))
	appearance.pose(delta,pace,gesture,look_angle,look_angle*.75 if reaction!=&"" else 0.0)

static func flat(value: Vector3) -> Vector3:
	return Vector3(value.x,0,value.z)
