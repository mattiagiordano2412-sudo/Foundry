class_name OrbitCamera
extends Node3D

var target: Node3D
var input: SandboxInput
var yaw := 0.0
var look_ahead := Vector3.ZERO
var pitch := -0.21
var boom: Node3D
var camera: Camera3D
var distance := 4.15
var actual_distance := 4.15
var shake := 0.0
var impact_fov := 0.0
var shake_angle := -.4
var phase := 0.0
var base_fov := 53.0
var follow_heading := false
var target_height := 1.13
var look_idle := 0.0
var probe := SphereShape3D.new()
var collision := PhysicsShapeQueryParameters3D.new()

func setup(subject: Node3D, controls: SandboxInput, tuning: SandboxTuning) -> void:
	process_physics_priority = 1
	target = subject
	input = controls
	distance = tuning.camera_distance
	actual_distance = distance
	position = target.position + Vector3.UP * 1.14
	boom = Node3D.new()
	add_child(boom)
	camera = Camera3D.new()
	base_fov = tuning.camera_fov
	camera.fov = base_fov
	camera.near = 0.09
	camera.current = true
	boom.add_child(camera)
	probe.radius = 0.19
	collision.collision_mask = 1
	collision.shape = probe

func reset_shot(anchor: Vector3,heading: float,tilt: float) -> void:
	global_position = anchor
	yaw = heading
	pitch = tilt
	look_ahead = Vector3.ZERO
	look_idle = 0.0
	actual_distance = distance
	shake = 0.0
	impact_fov = 0.0
	phase = 0.0
	camera.fov = base_fov

func kick(direction: Vector3, amplitude: float, fov_pulse: float) -> void:
	if amplitude>=shake and amplitude>0.0:
		var lateral := clampf(direction.dot(camera.global_basis.x),-1.0,1.0)
		shake_angle = -.40+lateral*.38
		shake = amplitude
		phase = PI*.5 if lateral>=0.0 else -PI*.5
	impact_fov = maxf(impact_fov,fov_pulse)

func _physics_process(delta: float) -> void:
	var look := input.take_look()
	look_idle = .9 if not look.is_zero_approx() else maxf(look_idle-delta,0.0)
	if follow_heading and look_idle<=0.0:
		yaw = lerp_angle(yaw,target.global_rotation.y,1.0-exp(-3.9*delta))
	yaw = wrapf(yaw - look.x * 0.0031, -PI, PI)
	pitch = clampf(pitch - look.y * 0.0028, -0.93, 0.44)
	var lead := Vector3.ZERO
	if target is CharacterBody3D:
		var movement: Vector3 = target.get_real_velocity()
		lead = Vector3(movement.x,0,movement.z)*.052
	look_ahead = look_ahead.lerp(lead,1.0-exp(-7.0*delta))
	var subject_anchor := target.global_position+Vector3.UP*target_height
	var focus := subject_anchor+look_ahead
	global_position = global_position.lerp(focus,1.0-exp(-15.0*delta))
	rotation.y = yaw
	boom.rotation.x = -pitch
	var arm := -boom.global_basis.z * distance
	var space := get_world_3d().direct_space_state
	collision.transform.origin = global_position
	var test_anchor := global_position.distance_squared_to(subject_anchor)>.16
	if target is CharacterBody3D:
		test_anchor = test_anchor or target.is_on_wall()
	var origin_blocked := false
	if test_anchor:
		# A swept query ignores a wall it starts inside. After a sudden turn
		# or checkpoint, recover from the last smoothed origin first.
		collision.motion = Vector3.ZERO
		if not space.intersect_shape(collision,1).is_empty():
			collision.transform.origin = subject_anchor
			if space.intersect_shape(collision,1).is_empty():
				global_position = subject_anchor
			else:
				origin_blocked = true
	collision.motion = arm
	var desired := .135
	if not origin_blocked:
		var safe := space.cast_motion(collision)
		desired = distance if safe.size()==0 else maxf(.135,distance*safe[0]-.035)
	actual_distance = minf(desired, lerpf(actual_distance, desired, 1.0-exp(-8.0*delta)))
	var bump := sin(phase)*shake
	camera.position = Vector3(bump*cos(shake_angle),bump*sin(shake_angle),-actual_distance)
	phase += delta*69
	shake = move_toward(shake,0.0,delta*.26)
	camera.rotation.y = PI
	if target is SandboxHero:
		var speed: float = Vector2(target.get_real_velocity().x,target.get_real_velocity().z).length()
		var feral_fov: float = 6.0*smoothstep(5.8,target.tuning.quad_speed,speed)*target.graph.quad_mix
		camera.fov = lerpf(camera.fov,base_fov+feral_fov,1.0-exp(-5.4*delta))+impact_fov*.36
		target.set_camera_visibility(actual_distance > 0.55)
	else:
		# A sprint or hit pulse must not leave the driving view permanently zoomed.
		camera.fov = lerpf(camera.fov,base_fov,1.0-exp(-5.4*delta))
	impact_fov = move_toward(impact_fov,0.0,delta*5.5)
