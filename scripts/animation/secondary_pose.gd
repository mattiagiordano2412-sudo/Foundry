class_name SecondaryPose
extends RefCounted

var rig: Skeleton3D
var joints := {}
var base_pose := {}
var feet: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var foot_tilts: Array[Quaternion] = [Quaternion.IDENTITY, Quaternion.IDENTITY]
var recovery: Array[Transform3D] = []
var recovery_mix := 1.0
var outgoing: Dictionary[int,Transform3D] = {}
var transition_duration := 0.0
var transition_elapsed := 0.0

var body_lean := Vector3.ZERO
var body_velocity := Vector3.ZERO
var head_lean := Vector3.ZERO
var head_velocity := Vector3.ZERO
var recoil := Vector3.ZERO
var recoil_velocity := Vector3.ZERO
var weight := Vector3.ZERO
var weight_velocity := Vector3.ZERO
var compression := 0.0
var compression_velocity := 0.0

func setup(skeleton: Skeleton3D) -> void:
	rig = skeleton
	for i in rig.get_bone_count():
		joints[rig.get_bone_name(i)] = i

func restore_base() -> void:
	for index in base_pose:
		set_local(index,base_pose[index])
	base_pose.clear()

func reset() -> void:
	restore_base()
	outgoing.clear()
	recovery.clear()
	feet.fill(Vector3.ZERO)
	foot_tilts.fill(Quaternion.IDENTITY)
	body_lean = Vector3.ZERO
	body_velocity = Vector3.ZERO
	head_lean = Vector3.ZERO
	head_velocity = Vector3.ZERO
	recoil = Vector3.ZERO
	recoil_velocity = Vector3.ZERO
	weight = Vector3.ZERO
	weight_velocity = Vector3.ZERO
	compression = 0.0
	compression_velocity = 0.0

func capture_transition(duration: float, live_bones: Array = [], only_bones: Array = []) -> void:
	outgoing.clear()
	for i in rig.get_bone_count():
		var bone := String(rig.get_bone_name(i))
		if bone not in live_bones and (only_bones.is_empty() or bone in only_bones):
			outgoing[i] = local_pose(i)
	transition_duration = duration
	transition_elapsed = 0.0

func local_pose(index: int) -> Transform3D:
	return Transform3D(Basis(rig.get_bone_pose_rotation(index)).scaled_local(rig.get_bone_pose_scale(index)),
		rig.get_bone_pose_position(index))

func set_local(index: int, pose: Transform3D) -> void:
	rig.set_bone_pose_position(index,pose.origin)
	rig.set_bone_pose_rotation(index,pose.basis.get_rotation_quaternion())
	rig.set_bone_pose_scale(index,pose.basis.get_scale())

func remember(index: int) -> void:
	if not base_pose.has(index):
		base_pose[index] = local_pose(index)

func mix_pose(start: Array[Transform3D], amount: float) -> void:
	for i in start.size():
		remember(i)
		set_local(i,start[i].interpolate_with(local_pose(i),amount))

func impulse(force: Vector3, offset: Vector3) -> void:
	var torque := offset.cross(force)
	recoil_velocity += (torque*2.15 + Vector3(force.z,0,-force.x)*0.20).limit_length(3.2)
	compression_velocity -= minf(force.length()*.065,.29)

func landing(fall_speed: float) -> void:
	compression_velocity -= clampf(fall_speed*.19,.22,1.15)

func drive(delta: float, lean_target: Vector3, shift_target: Vector3) -> void:
	# Separate damped masses let the chest move before the head and hands settle.
	body_velocity += ((lean_target-body_lean)*118.0-body_velocity*16.5)*delta
	body_lean += body_velocity*delta
	head_velocity += ((body_lean-head_lean)*102.0-head_velocity*13.0)*delta
	head_lean += head_velocity*delta
	weight_velocity += ((shift_target-weight)*175.0-weight_velocity*19.0)*delta
	weight += weight_velocity*delta
	recoil_velocity -= (recoil*138.0+recoil_velocity*15.0)*delta
	recoil = (recoil+recoil_velocity*delta).limit_length(0.20)
	compression_velocity -= (compression*205.0+compression_velocity*17.0)*delta
	compression = clampf(compression+compression_velocity*delta,-.065,.024)

func add_rotation(bone: StringName, angles: Vector3) -> void:
	if angles.length_squared()<0.0000005:
		return
	var index: int = joints[bone]
	remember(index)
	var rest := rig.get_bone_global_rest(index).basis.get_rotation_quaternion()
	var delta := rest.inverse()*Quaternion.from_euler(angles)*rest
	rig.set_bone_pose_rotation(index,rig.get_bone_pose_rotation(index)*delta)

func add_offset(bone: StringName, offset: Vector3) -> void:
	if offset.length_squared()<0.0000004:
		return
	var index: int = joints[bone]
	remember(index)
	var parent := rig.get_bone_parent(index)
	var parent_basis := rig.get_bone_global_pose(parent).basis
	rig.set_bone_pose_position(index,rig.get_bone_pose_position(index)+parent_basis.inverse()*offset)

func apply(delta: float) -> void:
	if not recovery.is_empty() and recovery_mix<1.0:
		mix_pose(recovery,recovery_mix)
	if not outgoing.is_empty():
		transition_elapsed += delta
		if transition_elapsed>=transition_duration:
			outgoing.clear()
		else:
			var amount := smoothstep(0.0,transition_duration,transition_elapsed)
			for index in outgoing:
				remember(index)
				set_local(index,outgoing[index].interpolate_with(local_pose(index),amount))
	add_offset(&"Pelvis",weight+Vector3.UP*compression*.51)
	add_offset(&"SpineUpper",Vector3.UP*compression*.25)
	add_offset(&"Neck",Vector3.UP*compression*.24)
	add_rotation(&"SpineLower",body_lean*.28+recoil*.35)
	add_rotation(&"Chest",body_lean*.72+recoil*.79)
	add_rotation(&"Neck",(head_lean-body_lean)*.37-recoil*.31)
	add_rotation(&"Head",head_lean*.28-body_lean*.73-recoil*.38)
	var lag := body_lean-head_lean
	for side in [&"L",&"R"]:
		var sign := 1.0 if side==&"L" else -1.0
		add_rotation("Clavicle_"+side,lag*.22+recoil*.16)
		add_rotation("Hand_"+side,Vector3(-lag.x*.78,sign*lag.z*.53,-lag.z*.74)+recoil*.29)

func place_feet() -> void:
	for i in 2:
		var side := "L" if i==0 else "R"
		if feet[i].length_squared()>0.000004:
			correct_leg(side,feet[i])
		if absf(foot_tilts[i].w)<.999999:
			var foot: int = joints["Foot_"+side]
			remember(foot)
			var current := rig.get_bone_global_pose(foot)
			current.basis = Basis(foot_tilts[i])*current.basis
			rig.set_bone_global_pose(foot,current)

func correct_leg(side: String, correction: Vector3) -> void:
	var thigh: int = joints["Thigh_"+side]
	var shin: int = joints["Shin_"+side]
	var foot: int = joints["Foot_"+side]
	solve_limb(thigh,shin,foot,rig.get_bone_global_pose(foot).origin+correction,Vector3.BACK)

func reach_arm(side: String, target: Vector3, direction: Vector3) -> void:
	var arm: int = joints["UpperArm_"+side]
	var elbow: int = joints["Forearm_"+side]
	var hand: int = joints["Hand_"+side]
	var outward := Vector3.RIGHT if side=="L" else Vector3.LEFT
	solve_limb(arm,elbow,hand,target,outward+Vector3.DOWN*.43)
	align_axis(hand,direction,.47)

func align_axis(index: int, direction: Vector3, amount: float) -> void:
	if direction.length_squared()<.001:
		return
	remember(index)
	var joint := rig.get_bone_global_pose(index)
	var tilt := Quaternion(joint.basis.y.normalized(),direction.normalized())
	joint.basis = Basis(Quaternion.IDENTITY.slerp(tilt,amount))*joint.basis
	rig.set_bone_global_pose(index,joint)

func solve_limb(first: int, joint: int, end: int, target: Vector3, fallback: Vector3) -> void:
	var a := rig.get_bone_global_pose(first)
	var b := rig.get_bone_global_pose(joint)
	var c := rig.get_bone_global_pose(end)
	var upper := a.origin.distance_to(b.origin)
	var lower := b.origin.distance_to(c.origin)
	var direction := (target-a.origin).normalized()
	if direction.length_squared()<.1:
		return
	var distance := clampf(target.distance_to(a.origin),absf(upper-lower)+.005,upper+lower-.002)
	var pole := b.origin-a.origin
	pole = (pole-direction*pole.dot(direction)).normalized()
	if pole.length_squared()<0.1:
		pole = (fallback-direction*fallback.dot(direction)).normalized()
	var along := (upper*upper+distance*distance-lower*lower)/(2.0*distance)
	var knee := a.origin+direction*along+pole*sqrt(maxf(0.0,upper*upper-along*along))
	var ankle := a.origin+direction*distance
	for index in [first,joint,end]:
		remember(index)
	a.basis = Basis(Quaternion((b.origin-a.origin).normalized(),(knee-a.origin).normalized()))*a.basis
	rig.set_bone_global_pose(first,a)
	var updated_joint := rig.get_bone_global_pose(joint)
	var lower_axis := rig.get_bone_global_pose(end).origin-updated_joint.origin
	updated_joint.basis = Basis(Quaternion(lower_axis.normalized(),(ankle-updated_joint.origin).normalized()))*updated_joint.basis
	rig.set_bone_global_pose(joint,updated_joint)
	c.origin = rig.get_bone_global_pose(end).origin
	rig.set_bone_global_pose(end,c)
