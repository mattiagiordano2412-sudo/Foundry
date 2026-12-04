class_name TaskForceGear
extends RefCounted

const MODEL: PackedScene = preload("res://assets/characters/task_force_gear.glb")
const Finish := preload("res://scripts/graphics/production_finish.gd")
const COMMON := {
	&"Head": &"Head",
	&"Chest": &"Chest",
	&"Pelvis": &"Pelvis",
	&"Glove_L": &"Hand_L",
	&"Glove_R": &"Hand_R",
}


static func equip(rig: Skeleton3D, archetype: StringName) -> void:
	var kit := MODEL.instantiate()
	for piece: StringName in COMMON:
		mount(kit, rig, piece, COMMON[piece])
	var shoulders := "Shoulder"
	match archetype:
		&"task_mobile": shoulders = "Mobile"
		&"task_heavy": shoulders = "Heavy"
	for side in ["_L", "_R"]:
		mount(kit, rig, shoulders + side, "UpperArm" + side)
		if archetype == &"task_heavy":
			mount(kit, rig, "Knee" + side, "Shin" + side)
	kit.free()


static func mount(kit: Node, rig: Skeleton3D, piece: StringName, bone: StringName) -> void:
	var mesh := kit.get_node(NodePath(piece)) as MeshInstance3D
	Finish.finish_armor(mesh)
	var rest := rig.get_bone_global_rest(rig.find_bone(bone))
	var offset := rest.affine_inverse() * mesh.transform
	var socket := BoneAttachment3D.new()
	socket.name = piece
	rig.add_child(socket)
	socket.bone_name = bone
	mesh.owner = null
	kit.remove_child(mesh)
	socket.add_child(mesh)
	mesh.transform = offset
