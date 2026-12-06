extends RefCounted

const MODULES := preload("res://assets/environment/world_art/exterior-kit.glb")
static var meshes := {}

static func mesh_for(id: StringName) -> Mesh:
	if meshes.is_empty():
		var kit := MODULES.instantiate()
		for piece: MeshInstance3D in kit.find_children("*","MeshInstance3D",true,false):
			meshes[StringName(piece.name)] = piece.mesh
		kit.free()
	return meshes.get(id)
