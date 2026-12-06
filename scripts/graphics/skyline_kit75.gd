extends RefCounted

const MODELS:=preload("res://assets/environment/skyline75/skyline-kit.glb")
static var meshes:Dictionary={}

static func mesh_for(name_value:StringName) -> Mesh:
	if meshes.is_empty():
		var sample:=MODELS.instantiate()
		for piece:MeshInstance3D in sample.find_children("*","MeshInstance3D",true,false):
			meshes[StringName(piece.name)]=piece.mesh
		sample.free()
	return meshes.get(name_value)
