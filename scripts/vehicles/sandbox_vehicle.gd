class_name SandboxVehicle
extends CharacterBody3D

signal civilian_notice(kind: StringName, point: Vector3, actor: SandboxVehicle, strength: float)

signal pedestrian_contact(victim: CharacterBody3D, point: Vector3, direction: Vector3, severity: float)

const HORN := preload("res://assets/civilians/horn.wav")
const IMPACT := preload("res://assets/audio/heavy_contact.wav")

const Surfaces := preload("res://scripts/vehicles/road_surface.gd")
const Effects := preload("res://scripts/vehicles/vehicle_effects.gd")
const Finish := preload("res://scripts/graphics/production_finish.gd")

const GRAVITY := 19.0
const SURFACE_ACCELERATION := 8.0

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
var wheel_mounts: Array[Vector3] = []
var wheel_spin: Array[Node3D] = []
var rear_wheels: Array[Node3D] = []
var brake_lenses: Array[StandardMaterial3D] = []
var reverse_lenses: Array[StandardMaterial3D] = []
var fork: Node3D
var effects: Effects
var rider: Node3D
var radius := .30
var wheelbase := 2.45
var is_bike := false
var dirt := false
var weather_traction := 1.0
var speed := 0.0
var steer := 0.0
var lean := 0.0
var gas_pitch := 0.0
var terrain_pose := Vector3.ZERO
var parked_ground_pending := true
var static_when_parked := false
var wheel_phase := 0.0
var controlled := false
var controls: SandboxInput
var surfaces: Surfaces
var spawn_pose := Transform3D.IDENTITY
var curb_contact := KinematicCollision3D.new()
var pedestrian_signals := false
var pedestrian_sound := true
var pedestrian_layer := 0
var notice_cooldown := 0.0
var horn_cooldown := 0.0
var warning_audio: AudioStreamPlayer3D

func build(spec: Array, dimensions: Dictionary, surface_map: Surfaces, player_controls: SandboxInput, model_override: PackedScene = null) -> void:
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
	floor_snap_length = .60
	floor_constant_speed = true
	floor_max_angle = deg_to_rad(clampf(25+handling[Tune.SUSPENSION_TRAVEL]*80,27,48))
	safe_margin = .015
	var collider := CollisionShape3D.new()
	var chassis := BoxShape3D.new()
	chassis.size = Vector3(span.x*.91,span.y*.84,span.z*.95)
	collider.shape = chassis
	collider.position.y = chassis.size.y*.5
	add_child(collider)
	var model: PackedScene = model_override if model_override != null else load("res://assets/vehicles/"+vehicle_id+".glb")
	visual = model.instantiate() as Node3D
	add_child(visual)
	for wheel: Node3D in visual.find_children("*_Wheel*","Node3D",true,false):
		wheels.append(wheel)
		wheel_mounts.append(wheel.position)
		wheel_spin.append(wheel.get_child(0) as Node3D)
		if "_WheelR" in String(wheel.name):
			rear_wheels.append(wheel)
	for part: MeshInstance3D in visual.find_children("*","MeshInstance3D",true,false):
		for index in part.mesh.get_surface_count():
			var source := part.get_active_material(index) as StandardMaterial3D
			if not source:
				continue
			if source.resource_name not in ["Tail brake lens","Reverse lens"]:
				Finish.finish_vehicle(part,index,source)
				continue
			var lens := source.duplicate() as StandardMaterial3D
			lens.roughness = .24
			lens.metallic_specular = .56
			lens.emission_enabled = true
			lens.emission = lens.albedo_color
			lens.emission_energy_multiplier = 0.0
			part.set_surface_override_material(index,lens)
			if source.resource_name=="Tail brake lens":
				brake_lenses.append(lens)
			else:
				reverse_lenses.append(lens)
	Finish.register_vehicle(visual,model,vehicle_id,span)
	effects = Effects.new()
	add_child(effects)
	effects.setup(vehicle_id,visual,rear_wheels,radius)
	if is_bike:
		fork = visual.find_child("scrambler_Fork",true,false) as Node3D
		rider = visual.find_child("scrambler_Rider",true,false) as Node3D
		if rider:
			rider.hide()
		visual.rotation.z = .13

func sit() -> void:
	controlled = true
	if static_when_parked: set_physics_process(true)
	collision_mask |= pedestrian_layer
	controls.take(&"horn")
	if rider:
		rider.show()

func park_at(point: Vector3, yaw: float) -> void:
	if static_when_parked: set_physics_process(true)
	position = point
	rotation.y = yaw
	spawn_pose = transform
	parked_ground_pending = true

func stop() -> void:
	controlled = false
	if static_when_parked: set_physics_process(true)
	collision_mask &= ~pedestrian_layer
	velocity = Vector3.ZERO
	speed = 0.0
	steer = 0.0
	lean = 0.0
	gas_pitch = 0.0
	parked_ground_pending = true
	for i in wheels.size():
		wheels[i].position = wheel_mounts[i]
		wheels[i].rotation.y = 0.0
	if fork:
		fork.basis = Basis.IDENTITY
	set_lenses(false,false)
	if rider:
		rider.hide()
		visual.rotation.z = .13

func settle_parked() -> void:
	# CharacterBody stays upright so contacts, steering and camera do not change.
	# Once when parking, sample the actual contact patch beneath each axle.
	if not is_inside_tree() or not is_instance_valid(visual):
		return
	parked_ground_pending=false
	var state := get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(Vector3.ZERO,Vector3.ZERO,1,[get_rid()])
	var front := Vector2.ZERO
	var rear := Vector2.ZERO
	var left := Vector2.ZERO
	var right := Vector2.ZERO
	var y_sum := 0.
	var count := 0
	var center_height := global_position.y
	query.from = global_position+Vector3.UP*.65
	query.to = global_position-Vector3.UP*1.25
	var center := state.intersect_ray(query)
	if center.is_empty() or center.normal.y<.71:
		return
	center_height=float(center.position.y)
	var pivot_up:Vector3=global_basis.inverse()*center.normal
	var contacts:=PackedFloat32Array()
	for i in wheel_mounts.size():
		var mount:=wheel_mounts[i]
		var point:=to_global(Vector3(mount.x,0,mount.z))
		query.from=point+Vector3.UP*1.20
		query.to=point-Vector3.UP*1.40
		var hit := state.intersect_ray(query)
		if hit.is_empty() or hit.normal.y<.71 or absf(hit.position.y-center_height)>1.12:
			contacts.append(INF)
			continue
		var y:float=hit.position.y
		var sample_pair:=Vector2(y,1.)
		contacts.append(y)
		if mount.z>0.: front+=sample_pair
		else: rear+=sample_pair
		if mount.x<-.05: left+=sample_pair
		elif mount.x>.05: right+=sample_pair
		y_sum+=y
		count+=1
	var nose_slope:float=-pivot_up.z/maxf(pivot_up.y,.5)
	if front.y>0. and rear.y>0.:
		nose_slope=(front.x/front.y-rear.x/rear.y)/maxf(wheelbase,.3)
	var side_slope:float=-pivot_up.x/maxf(pivot_up.y,.5)
	if left.y>0. and right.y>0.:
		var axle_width:=0.
		for w in wheel_mounts: axle_width=maxf(axle_width,absf(w.x)*2.)
		side_slope=(right.x/right.y-left.x/left.y)/maxf(axle_width,.30)
	var pitch:=clampf(-atan(nose_slope),-.44,.44)
	var roll:=clampf(atan(side_slope),-.38,.38)
	var centre:=y_sum/float(count) if count>0 else center_height
	terrain_pose=Vector3(pitch,clampf(centre-global_position.y,-.85,.54),roll)
	visual.position.y=terrain_pose.y
	visual.rotation=Vector3(pitch,0,roll+(.09 if is_bike else 0.))
	for i in wheel_mounts.size():
		if not is_finite(contacts[i]):
			continue
		var w:=wheel_mounts[i]
		var bottom:=w-Vector3.UP*radius
		var residual:=contacts[i]-visual.to_global(bottom).y
		wheels[i].position.y=w.y+clampf(residual/maxf(visual.global_basis.y.y,.75),-.16,.16)

func _physics_process(delta: float) -> void:
	if not controlled:
		if parked_ground_pending: settle_parked()
		if static_when_parked: set_physics_process(false)
		return
	if global_position.y < -2.0:
		transform = spawn_pose
		velocity = Vector3.ZERO
		speed = 0.0
	var axis := controls.move_vector()
	if pedestrian_signals:
		horn_cooldown = maxf(0.0,horn_cooldown-delta)
		if controls.take(&"horn") and not controls.blocked and horn_cooldown<=0.0:
			horn_cooldown = .85
			audible_notice(HORN,-13.0)
			civilian_notice.emit(&"horn",global_position,self,1.0)
	step_drive(delta,axis,controls.vehicle_brake or Input.is_physical_key_pressed(KEY_SPACE) or controls.blocked)

func step_drive(delta: float, axis: Vector2, brake: bool) -> void:
	var forward := global_basis.z
	var right := global_basis.x
	var longitudinal := velocity.dot(forward)
	var previous_longitudinal := longitudinal
	var throttle := -axis.y
	var floor_hit := is_on_floor()
	var floor_normal := get_floor_normal() if floor_hit else Vector3.UP
	# The plane already supplies vertical contact. Apply only the horizontal
	# component of gravity along its tangent to the tyres.
	var slope := Vector3(floor_normal.x,0,floor_normal.z)*floor_normal.y*SURFACE_ACCELERATION
	longitudinal += slope.dot(forward)*delta
	dirt = surfaces.is_dirt(global_position)
	var base_grip := handling[Tune.DIRT_GRIP] if dirt else handling[Tune.ASPHALT_GRIP]
	var grip := base_grip*lerpf(1.,weather_traction,.50 if dirt else 1.)
	var acceleration := handling[Tune.ACCELERATION]
	if dirt:
		acceleration *= clampf(.54+grip*.062,.60,1.03)
	var maximum := handling[Tune.TOP_SPEED] * (clampf(.55+grip*.062,.60,.99) if dirt else 1.0)
	# Reverse begins only after braking a forward roll to walking speed.
	var braking := brake or throttle<-.10 and longitudinal>1.0 or throttle>.10 and longitudinal<-.9
	if braking:
		# With the brakes applied, the tyre resists most of the slope force.
		longitudinal -= slope.dot(forward)*delta*.78
		longitudinal = move_toward(longitudinal,0.0,handling[Tune.BRAKE]*(.77 if dirt else 1.0)*lerpf(1.,weather_traction,.72)*delta)
	elif absf(throttle)>.06 and floor_hit:
		var drive := throttle * acceleration * lerpf(1.0,.25,clampf(absf(longitudinal)/maximum,0,1))
		longitudinal = clampf(longitudinal+drive*delta,-maximum*.28,maximum)
	else:
		var rolling_drag := 1.27 if dirt else (.43 if is_bike else .64)
		longitudinal = move_toward(longitudinal,0.0,rolling_drag*delta)
		# Gravity may carry the car to its limit but must not build new overspeed.
		# Already-existing momentum still bleeds off naturally at surface changes.
		longitudinal = clampf(longitudinal,minf(-maximum*.28,previous_longitudinal),maxf(maximum,previous_longitudinal))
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
		side_velocity += slope.dot(right)*delta
		if braking:
			side_velocity = move_toward(side_velocity,0.0,handling[Tune.BRAKE]*.54*lerpf(1.,weather_traction,.65)*delta)
		side_velocity *= exp(-grip*(1.0-.82*slip)*delta)
	var drive := global_basis.z*longitudinal+global_basis.x*side_velocity
	if floor_hit and floor_normal.y<.999:
		# Follow the surface tangent on climbs instead of feeding a horizontal
		# vector into the next uphill triangle at every physics step.
		drive.y = -(floor_normal.x*drive.x+floor_normal.z*drive.z)/floor_normal.y
		velocity = drive-floor_normal*.055
	else:
		velocity = drive+Vector3.UP*(velocity.y-GRAVITY*delta)
	var old_position := global_position
	move_and_slide()
	var stepped := false
	if floor_hit and is_on_wall() and absf(longitudinal)>.20 and not braking:
		var requested_motion := Vector3(drive.x,0,drive.z)*delta
		stepped = climb_curb(requested_motion-direction_travel(old_position))
		if stepped:
			velocity = drive
	if pedestrian_signals and not stepped:
		notice_collision(delta,drive)
	if floor_hit and not is_on_floor():
		# Automatic snapping ignores upward velocity at the crest.
		apply_floor_snap()
	speed = (direction_travel(old_position)/delta if stepped else get_real_velocity()).dot(global_basis.z)
	if is_on_wall() and not stepped:
		speed *= .65
	update_visual(delta,turn_rate,throttle,braking)
	effects.step_exhaust(delta,speed,throttle,braking,dirt,is_on_floor())

func direction_travel(from: Vector3) -> Vector3:
	return (global_position-from)*Vector3(1,0,1)

func climb_curb(remaining: Vector3) -> bool:
	if remaining.length_squared()<.00002:
		return false
	var raised := global_transform
	var lift := Vector3.UP*clampf(.11+handling[Tune.SUSPENSION_TRAVEL]*.35,.14,.20)
	if test_move(raised,lift,null,safe_margin):
		return false
	raised.origin += lift
	if test_move(raised,remaining,null,safe_margin):
		return false
	raised.origin += remaining
	if not test_move(raised,-lift-Vector3.UP*.025,curb_contact,safe_margin):
		return false
	var rise := lift.y+curb_contact.get_travel().y
	if rise<.027 or curb_contact.get_normal().y<cos(floor_max_angle):
		return false
	global_position = raised.origin+curb_contact.get_travel()
	return true

func notice_collision(delta: float, incoming: Vector3) -> void:
	notice_cooldown = maxf(0.0,notice_cooldown-delta)
	if incoming.length_squared()<15.0:
		return
	for i in get_slide_collision_count():
		var contact := get_slide_collision(i)
		var normal := contact.get_normal()
		var severity := -incoming.dot(normal)
		if absf(normal.y)>=.48 or severity<=3.8:
			continue
		var victim := contact.get_collider() as CharacterBody3D
		if victim and victim.collision_layer & pedestrian_layer:
			pedestrian_contact.emit(victim,contact.get_position(),-normal,severity)
		elif notice_cooldown<=0.0 and severity>4.6:
			notice_cooldown = 1.65
			audible_notice(IMPACT,-10.0)
			civilian_notice.emit(&"crash",contact.get_position(),self,severity)

func audible_notice(clip: AudioStream, volume: float) -> void:
	if not pedestrian_sound:
		return
	if not is_instance_valid(warning_audio):
		warning_audio = AudioStreamPlayer3D.new()
		warning_audio.max_distance = 43.0
		warning_audio.unit_size = 7.2
		warning_audio.position.y = .74
		add_child(warning_audio)
	warning_audio.stream = clip
	warning_audio.volume_db = volume
	warning_audio.play()

func update_visual(delta: float, turn_rate: float, throttle: float, braking: bool, track_normal:=Vector3.ZERO) -> void:
	var force := turn_rate*absf(speed)
	if is_bike:
		# Low-speed balance holds the bike upright while its fork still turns.
		var weight := smoothstep(.7,5.2,absf(speed))
		lean = lerpf(lean,clampf(-force*.057,-.57,.57)*weight,1.0-exp(-7.3*delta))
	else:
		lean = lerpf(lean,clampf(force*handling[Tune.SUSPENSION_TRAVEL]*.050,-.17,.17),1.0-exp(-delta*(5.6-10.0*handling[Tune.SUSPENSION_TRAVEL])))
	gas_pitch = lerpf(gas_pitch,(.045 if braking else -throttle*.024)*handling[Tune.SUSPENSION_TRAVEL]/.15,1.0-exp(-5.4*delta))
	wheel_phase = wrapf(wheel_phase+speed/maxf(radius,.1)*delta,-PI,PI)
	var bump := sin(wheel_phase*1.6)*handling[Tune.SUSPENSION_TRAVEL]*.20*smoothstep(1.5,8,absf(speed)) if dirt else 0.0
	var target_pose := Vector3.ZERO
	if is_on_floor() or track_normal.length_squared()>.8:
		var n := global_basis.inverse() * (get_floor_normal() if is_on_floor() else track_normal)
		var support := (absf(n.x)*span.x*.455+absf(n.z)*span.z*.475)/maxf(n.y,.5)
		target_pose = Vector3(atan2(n.z,n.y),-minf(support,.85) if is_on_floor() else 0.,-atan2(n.x,n.y))
	terrain_pose = terrain_pose.lerp(target_pose,1.0-exp(-11.0*delta))
	visual.position.y = bump+terrain_pose.y
	visual.rotation = Vector3(gas_pitch+terrain_pose.x,0,lean+terrain_pose.z)
	if fork:
		fork.basis = Basis(Vector3(0,.92,-.39).normalized(),steer)
	for i in wheels.size():
		var wheel := wheels[i]
		var front := "_WheelF" in String(wheel.name)
		if not is_bike and front:
			wheel.rotation.y = steer
		if not is_bike:
			var mount := wheel_mounts[i]
			var flex := (gas_pitch*mount.z-lean*mount.x)*.58
			wheel.position.y = mount.y+flex-bump*.65
		var wheel_speed := speed-turn_rate*wheel_mounts[i].x
		wheel_spin[i].rotation.x = wrapf(wheel_spin[i].rotation.x+wheel_speed/radius*delta,-PI,PI)
	set_lenses(braking,speed<-.24)

func set_lenses(braking: bool, reversing: bool) -> void:
	for lens in brake_lenses:
		lens.emission_energy_multiplier = 1.65 if braking else (.19 if controlled else 0.0)
	for lens in reverse_lenses:
		lens.emission_energy_multiplier = .92 if reversing else 0.0
