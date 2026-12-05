class_name HurtboxRig
extends Node3D

var skeleton: Skeleton3D
var bones: Array[int] = []
var areas: Array[Area3D] = []
var layer := 4

func setup(actor: CharacterBody3D, rig: Skeleton3D, own_layer := 4, sizing := 1.0, width := 1.0, arm_width := 1.0, tracked: Array[StringName] = []) -> void:
	skeleton = rig
	layer = own_layer
	name = "Hurtboxes"
	for row in BodyRegions.LAYOUT:
		if not tracked.is_empty() and not tracked.has(row[0]):
			continue
		var area := Area3D.new()
		area.name = row[0]
		area.monitoring = false
		area.monitorable = true
		area.collision_layer = layer
		area.collision_mask = 0
		area.set_meta(&"damageable",actor)
		area.set_meta(&"region",row[1])
		var collider := CollisionShape3D.new()
		var shape := CapsuleShape3D.new()
		var region := String(row[1])
		shape.radius = float(row[2])*sizing*width*(arm_width if region.begins_with("arm_") else 1.0)
		shape.height = maxf(shape.radius*2,float(row[3])*sizing)
		collider.shape = shape
		collider.position.y = float(row[4])*sizing
		area.add_child(collider)
		add_child(area)
		areas.append(area)
		bones.append(skeleton.find_bone(row[0]))
	sync_pose()

func sync_pose() -> void:
	for i in areas.size():
		var pose := skeleton.global_transform*skeleton.get_bone_global_pose(bones[i])
		areas[i].global_transform = pose.orthonormalized()

func set_enabled(value: bool) -> void:
	for area in areas:
		area.collision_layer = layer if value else 0
