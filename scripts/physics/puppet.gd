class_name PhysicalPuppet
extends Node

const LINKS := [
	["Pelvis",0.125,0.28,7.2,0.095,24.0], ["Chest",0.14,0.31,6.1,0.065,33.0],
	["Head",0.235,0.49,4.4,0.218,28.0],
	["UpperArm_L",0.071,0.245,1.65,0.116,53.0], ["Forearm_L",0.061,0.21,1.25,0.092,62.0],
	["Hand_L",0.067,0.15,0.72,0.065,30.0],
	["UpperArm_R",0.071,0.245,1.65,0.116,53.0], ["Forearm_R",0.061,0.21,1.25,0.092,62.0],
	["Hand_R",0.067,0.15,0.72,0.065,30.0],
	["Thigh_L",0.086,0.28,2.95,0.127,53.0], ["Shin_L",0.066,0.245,2.15,0.111,52.0],
	["Foot_L",0.067,0.16,0.85,0.049,27.0],
	["Thigh_R",0.086,0.28,2.95,0.127,53.0], ["Shin_R",0.066,0.245,2.15,0.111,52.0],
	["Foot_R",0.067,0.16,0.85,0.049,27.0]]
var skeleton: Skeleton3D
var simulator: PhysicalBoneSimulator3D
var bodies: Array[PhysicalBone3D] = []
var running := false
var mass_multiplier := 1.0
var material := PhysicsMaterial.new()

func setup(rig: Skeleton3D) -> void:
	skeleton = rig

func build() -> void:
	simulator = PhysicalBoneSimulator3D.new()
	simulator.name = "Puppet"
	skeleton.add_child(simulator)
	material.friction = 0.86
	material.bounce = 0.025
	for link in LINKS:
		var physical := PhysicalBone3D.new()
		physical.name = link[0] + "_Dynamic"
		physical.collision_layer = 8
		physical.collision_mask = 1
		physical.mass = float(link[3])*mass_multiplier
		physical.friction = material.friction
		physical.bounce = material.bounce
		physical.linear_damp = 1.65
		physical.angular_damp = 3.8
		physical.body_offset = Transform3D(Basis.IDENTITY, Vector3.UP*float(link[4]))
		simulator.add_child(physical)
		physical.set("bone_name",link[0])
		physical.joint_type = PhysicalBone3D.JOINT_TYPE_NONE if bodies.is_empty() else PhysicalBone3D.JOINT_TYPE_CONE
		if not bodies.is_empty():
			physical.set("joint_constraints/swing_span",link[5])
			physical.set("joint_constraints/twist_span",minf(link[5],32.0))
			physical.set("joint_constraints/bias",0.25)
			physical.set("joint_constraints/softness",0.80)
			physical.set("joint_constraints/relaxation",1.3)
		var collider := CollisionShape3D.new()
		var shape := CapsuleShape3D.new()
		shape.radius = link[1]
		shape.height = link[2]
		collider.shape = shape
		physical.add_child(collider)
		bodies.append(physical)

func start(velocity: Vector3, impulse: Vector3, contact: Vector3) -> void:
	if simulator == null:
		build()
	skeleton.force_update_all_bone_transforms()
	simulator.active = true
	simulator.physical_bones_start_simulation()
	var nearest := bodies[0]
	var best := INF
	for bone in bodies:
		bone.linear_velocity = velocity.limit_length(3.0)
		bone.angular_velocity = Vector3.ZERO
		var distance := bone.global_position.distance_squared_to(contact)
		if distance < best:
			best = distance
			nearest = bone
	bodies[0].apply_central_impulse(impulse*2.35)
	nearest.apply_impulse(impulse*1.35, (contact-nearest.global_position).limit_length(0.20))
	running = true

func clamp_velocities() -> void:
	for bone in bodies:
		if bone.linear_velocity.length_squared() > 49:
			bone.linear_velocity = bone.linear_velocity.limit_length(7.0)
		if bone.angular_velocity.length_squared() > 144:
			bone.angular_velocity = bone.angular_velocity.limit_length(12.0)

func bone_world() -> Array[Transform3D]:
	var transforms: Array[Transform3D] = []
	var simulated := {}
	for physical in bodies:
		simulated[physical.get_bone_id()] = physical.global_transform * physical.body_offset.affine_inverse()
	for i in skeleton.get_bone_count():
		var parent := skeleton.get_bone_parent(i)
		var pose := Transform3D(Basis(skeleton.get_bone_pose_rotation(i)).scaled(skeleton.get_bone_pose_scale(i)),
			skeleton.get_bone_pose_position(i))
		var fallback := (transforms[parent] if parent >= 0 else skeleton.global_transform) * pose
		transforms.append(simulated.get(i,fallback))
	return transforms

func stop() -> void:
	if simulator == null:
		return
	simulator.physical_bones_stop_simulation()
	simulator.active = false
	running = false
