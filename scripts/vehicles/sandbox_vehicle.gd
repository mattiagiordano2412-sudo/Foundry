class_name SandboxVehicle
extends CharacterBody3D

const Surfaces := preload("res://scripts/vehicles/road_surface.gd")

enum Tune {
	ACCELERATION, BRAKE, ASPHALT_GRIP, DIRT_GRIP, STEERING,
	SUSPENSION_TRAVEL, TOP_SPEED, POWER_SLIP, STEERING_RESPONSE,
}
var display_name := ""
var vehicle_id := ""
var handling := PackedFloat32Array()
var span := Vector3.ZERO
var visual: Node3D
var wheels: Array[Node3D] = []
var rider: Node3D
var radius := .30
var wheelbase := 2.45
var is_bike := false
var dirt := false
var speed := 0.0
var steer := 0.0
var lean := 0.0
var gas_pitch := 0.0
var wheel_phase := 0.0
var controlled := false
var controls: SandboxInput
var surfaces: Surfaces
var spawn_pose := Transform3D.IDENTITY

func build(spec: Array, dimensions: Dictionary, surface_map: Surfaces, player_controls: SandboxInput) -> void:
	vehicle_id = spec[0]
	name = vehicle_id
	display_name = spec[1]
	handling = PackedFloat32Array(spec[5])
	span = Vector3(dimensions.size[0], dimensions.size[1],dimensions.size[2])
	wheelbase = dimensions.wheelbase
	radius = dimensions.radius
	is_bike = vehicle_id=="scrambler"
	surfaces = surface_map
	controls = player_controls
	collision_layer = 1
	collision_mask = 1 | 2
	floor_snap_length = .30
	floor_max_angle = deg_to_rad(clampf(25+handling[Tune.SUSPENSION_TRAVEL]*80,27,48))
	safe_margin = .015
	var collider := CollisionShape3D.new()
	var chassis := BoxShape3D.new()
	chassis.size = Vector3(span.x*.91,span.y*.84,span.z*.95)
	collider.shape = chassis
	collider.position.y = chassis.size.y*.5
	add_child(collider)
	var model: PackedScene = load("res://assets/vehicles/"+vehicle_id+".glb")
	visual = model.instantiate() as Node3D
	add_child(visual)
	for wheel in visual.find_children("*_Wheel*","Node3D",true,false):
		wheels.append(wheel)
	if is_bike:
		rider = visual.find_child("scrambler_Rider",true,false) as Node3D
		if rider:
			rider.hide()
		visual.rotation.z = .13

func sit() -> void:
	controlled = true
	if rider:
		rider.show()

func park_at(point: Vector3, yaw: float) -> void:
	position = point
	rotation.y = yaw
	spawn_pose = transform

func stop() -> void:
	controlled = false
	velocity = Vector3.ZERO
	speed = 0.0
	steer = 0.0
	if rider:
		rider.hide()
		visual.rotation.z = .13

func _physics_process(delta: float) -> void:
	if not controlled:
		return
	if global_position.y < -2.0:
		transform = spawn_pose
		velocity = Vector3.ZERO
		speed = 0.0
	var axis := controls.move_vector()
	step_drive(delta,axis,controls.vehicle_brake or Input.is_physical_key_pressed(KEY_SPACE) or controls.blocked)

func step_drive(delta: float, axis: Vector2, brake: bool) -> void:
	var forward := global_basis.z
	var right := global_basis.x
	var longitudinal := velocity.dot(forward)
	var throttle := -axis.y
	var floor_hit := is_on_floor()
	dirt = surfaces.is_dirt(global_position)
	var grip := handling[Tune.DIRT_GRIP] if dirt else handling[Tune.ASPHALT_GRIP]
	var acceleration := handling[Tune.ACCELERATION]
	if dirt:
		acceleration *= clampf(.54+grip*.062,.60,1.03)
	var maximum := handling[Tune.TOP_SPEED] * (clampf(.55+grip*.062,.60,.99) if dirt else 1.0)
	# Reverse begins only after braking a forward roll to walking speed.
	var braking := brake or throttle<-.10 and longitudinal>1.0 or throttle>.10 and longitudinal<-.9
	if braking:
		longitudinal = move_toward(longitudinal,0.0,handling[Tune.BRAKE]*(.77 if dirt else 1.0)*delta)
	elif absf(throttle)>.06 and floor_hit:
		var drive := throttle * acceleration * lerpf(1.0,.25,clampf(absf(longitudinal)/maximum,0,1))
		longitudinal = clampf(longitudinal+drive*delta,-maximum*.28,maximum)
	else:
		longitudinal = move_toward(longitudinal,0.0,(1.27 if dirt else .64)*delta)
	if dirt and handling[Tune.SUSPENSION_TRAVEL]<.105:
		# The low cars lose speed when the chassis rides close to rough ground.
		longitudinal = move_toward(longitudinal,0.0,(.105-handling[Tune.SUSPENSION_TRAVEL])*24.0*delta)

	var desired := -axis.x*deg_to_rad(handling[Tune.STEERING])
	var ratio := absf(longitudinal)/handling[Tune.TOP_SPEED]
	var stiffness := lerpf(2.4,8.5,handling[Tune.STEERING_RESPONSE])
	var angle_limit := lerpf(1.0,.42,smoothstep(.15,.83,ratio))
	if is_bike:
		angle_limit = lerpf(1.0,.24,smoothstep(.09,.70,ratio))
	steer = lerpf(steer,desired*angle_limit,1.0-exp(-stiffness*delta))
	var turn_rate := clampf(tan(steer)*longitudinal/wheelbase,-1.47,1.47)
	if floor_hit:
		rotation.y += turn_rate*delta
	var side_velocity := velocity.dot(right)-longitudinal*sin(turn_rate*delta)
	var slip := handling[Tune.POWER_SLIP]*smoothstep(2.0,11.0,absf(longitudinal))*maxf(throttle,0.0)*absf(axis.x)
	if slip>.03:
		side_velocity -= turn_rate*slip*delta*3.1
	if floor_hit:
		side_velocity *= exp(-grip*(1.0-.82*slip)*delta)
	velocity = global_basis.z*longitudinal+global_basis.x*side_velocity+Vector3.UP*(velocity.y-19.0*delta)
	move_and_slide()
	speed = get_real_velocity().dot(global_basis.z)
	if is_on_wall():
		speed *= .65
	update_visual(delta,turn_rate,throttle,braking)

func update_visual(delta: float, turn_rate: float, throttle: float, braking: bool) -> void:
	var force := turn_rate*absf(speed)
	if is_bike:
		# Low-speed balance holds the bike upright while its fork still turns.
		var weight := smoothstep(.7,5.2,absf(speed))
		lean = lerpf(lean,clampf(-force*.057,-.57,.57)*weight,1.0-exp(-7.3*delta))
	else:
		lean = lerpf(lean,clampf(force*handling[Tune.SUSPENSION_TRAVEL]*.050,-.17,.17),1.0-exp(-delta*(5.6-10.0*handling[Tune.SUSPENSION_TRAVEL])))
	gas_pitch = lerpf(gas_pitch,(-.045 if braking else throttle*.024)*handling[Tune.SUSPENSION_TRAVEL]/.15,1.0-exp(-5.4*delta))
	wheel_phase = wrapf(wheel_phase+speed/maxf(radius,.1)*delta,-PI,PI)
	var bump := sin(wheel_phase*1.6)*handling[Tune.SUSPENSION_TRAVEL]*.20*smoothstep(1.5,8,absf(speed)) if dirt else 0.0
	visual.position.y = bump
	visual.rotation = Vector3(gas_pitch,0,lean)
	for wheel in wheels:
		wheel.rotation.y = steer if "_WheelF" in String(wheel.name) else 0.0
		var spin := wheel.get_child(0) as Node3D
		if spin:
			spin.rotation.x = wheel_phase
