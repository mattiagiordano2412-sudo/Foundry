class_name ProtectivePose
extends RefCounted

var pose: SecondaryPose
var amount := 0.0
var zone: StringName = &"upper_torso"
var localized_x := 0.0
var target_global := Vector3.ZERO

func configure(rig_pose: SecondaryPose) -> void:
	pose = rig_pose

func start(region: StringName, local_contact: Vector3) -> void:
	zone = region
	localized_x = clampf(local_contact.x,-.14,.14)
	amount = minf(amount,.22)

func apply(delta: float, permitted: bool, intensity: float, front: Vector3) -> void:
	var target_amount := clampf(intensity,.20,.94) if permitted else 0.0
	amount = lerpf(amount,target_amount,1-exp(-(6.0 if permitted else 10.0)*delta))
	if amount<.009:
		return
	var side := "R" if String(zone).ends_with("left") else "L"
	if String(zone).ends_with("torso"):
		side = "R" if localized_x>0 else "L"
	var skeleton := pose.rig
	var outward := (skeleton.global_basis.inverse()*front).normalized()
	var chest: int = pose.joints[&"Chest"]
	var chest_point := skeleton.get_bone_global_pose(chest).origin
	var target_bone: int = pose.joints[BodyRegions.bone_for(zone)]
	var marker := skeleton.get_bone_global_pose(target_bone)
	var lateral := marker.origin-chest_point
	var goal := marker.origin+outward*.175
	if String(zone).begins_with("shoulder"):
		goal = marker.origin+marker.basis.y*.131+outward*.145-Vector3.UP*.032
	elif String(zone).begins_with("arm") or String(zone).begins_with("hand"):
		goal = chest_point+lateral.limit_length(.24)+outward*.20-Vector3.UP*.094
	elif String(zone).ends_with("torso"):
		var right := outward.cross(Vector3.UP).normalized()
		goal = chest_point+right*localized_x+outward*.246-Vector3.UP*(.16 if zone==&"lower_torso" else .05)
	var hand: int = pose.joints["Hand_"+side]
	var wrist := skeleton.get_bone_global_pose(hand).origin
	target_global = skeleton.to_global(goal)
	var arc := outward*(.062*sin(PI*amount))+Vector3.UP*(.023*sin(PI*amount))
	var angle := -outward*.51+Vector3.UP*.50+(goal-wrist).normalized()*.22
	pose.reach_arm(side,wrist.lerp(goal,amount)+arc,angle.normalized())
