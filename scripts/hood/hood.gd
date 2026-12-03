extends Node3D

func _ready() -> void:
	# Coplanar paint, joints and paving receive shadows from the surrounding art.
	# Keeping the flat surfaces out of the caster pass avoids ground self-shadowing.
	for surface in find_children("*NoShadow", "MeshInstance3D", true, false):
		(surface as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
