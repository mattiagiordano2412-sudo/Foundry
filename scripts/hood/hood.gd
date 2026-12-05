extends Node3D

const WeatherGround := preload("res://scripts/graphics/weather/local_ground.gd")
const Atelier := preload("res://scripts/hood/hood_atelier.gd")
const Finish := preload("res://scripts/graphics/production_finish.gd")

func _ready() -> void:
	# Coplanar paint, joints and paving receive shadows from the surrounding art.
	# Keeping the flat surfaces out of the caster pass avoids ground self-shadowing.
	for surface in find_children("*NoShadow", "MeshInstance3D", true, false):
		(surface as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for surface: MeshInstance3D in find_children("*","MeshInstance3D",true,false):
		if not surface.mesh:
			continue
		for i in surface.mesh.get_surface_count():
			var material := surface.get_active_material(i) as StandardMaterial3D
			if material:
				var porosity:=WeatherGround.hood_kind(material.resource_name)
				if porosity>=0.:
					surface.set_surface_override_material(i,WeatherGround.porch_material(material,porosity))
					continue
				var finished := Finish.environment_finish(material)
				if finished!=material:
					surface.set_surface_override_material(i,finished)
	Atelier.attach(self,OS.has_feature("mobile") or "--island-mobile" in OS.get_cmdline_user_args())
