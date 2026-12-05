extends RefCounted

const COAT := preload("res://assets/vehicles/coat_variant.gdshader")

# Slot 0 is Blender's source pigment. These match the authored ImageGen swatch
# centers, not just their apparent color under one set of lights.
const SWATCHES := {
	"work_pickup": [Color("#ae5833"), Color("#68744d"), Color("#8a5e48"), Color("#5d6e7c")],
	"short_4x4": [Color("#67764e"), Color("#ad7958"), Color("#a3855c"), Color("#666b63")],
	"station_wagon": [Color("#4d7b80"), Color("#8b5861"), Color("#71828d"), Color("#65816e")],
	"family_suv": [Color("#b09468"), Color("#b9b8a7"), Color("#71858b"), Color("#917759")],
	"work_van": [Color("#c8bba3"), Color("#8498a2"), Color("#acb4b1"), Color("#a88d69")],
	"nineties_hatch": [Color("#9684ae"), Color("#a76d56"), Color("#a89263"), Color("#73948f")],
	"city_compact": [Color("#5f95bb"), Color("#6a9c8b"), Color("#a56358"), Color("#857598")],
	"used_sedan": [Color("#7a4a48"), Color("#996b52"), Color("#697b8e"), Color("#727d80")],
	"lowrider": [Color("#7b6098"), Color("#5d81a4"), Color("#a66072"), Color("#526e68")],
	"muscle": [Color("#b24232"), Color("#943935"), Color("#6b7190"), Color("#9d5743")],
	"sport_coupe": [Color("#316d50"), Color("#59618e"), Color("#426686"), Color("#b1a584")],
	"taxi": [Color("#cf9234"), Color("#d7a348"), Color("#d7b346"), Color("#c4813b")],
	"delivery_van": [Color("#7ba58d"), Color("#9c7859"), Color("#b6b2a1"), Color("#727f8a")],
	"minivan": [Color("#9f4e61"), Color("#a47174"), Color("#718489"), Color("#b1a685")],
	"scrambler": [Color("#6f783a"), Color("#936046"), Color("#587271"), Color("#9a8059")],
}
# Index order is FleetCatalog. Each row serves the existing, registered parking
# spots in that scene. Keep the taxi yellow and the camp's 4x4 and bike olive.
const PINE_HOOD := [1,0,2,0,0,1,1,2,0,1,1,0,2,2,0]
const COMPACT_ISLAND := [2,1,1,2,0,3,2,1,2,2,3,1,1,1,1]
const METROPOLIS := [3,2,3,1,2,2,3,3,1,3,2,2,3,3,2]
static var shared_coats := {}

static func variant_for(index: int, placement: Vector4, hometown: bool) -> int:
	if hometown:
		return PINE_HOOD[index]
	# The compact island is below 180 m on either axis; the Metropolis parking
	# network is already 500+ m from the origin. No new parking or physics.
	return METROPOLIS[index] if maxf(absf(placement.x),absf(placement.z))>275.0 else COMPACT_ISLAND[index]

static func is_paint(name: String, key: String) -> bool:
	var label := name.to_lower()
	return label.begins_with(key+" matched enamel") or (
		label.begins_with("painted") and label.contains(key)) or (
		key=="used_sedan" and label.begins_with("used sedan painted sill"))

static func apply(visual: Node3D, key: String, variant: int) -> int:
	if variant==0 or not SWATCHES.has(key):
		return 0
	var palette: Array = SWATCHES[key]
	if variant<0 or variant>=palette.size():
		return 0
	var changed := 0
	for part: MeshInstance3D in visual.find_children("*","MeshInstance3D",true,false):
		if not part.mesh:
			continue
		for i in part.mesh.get_surface_count():
			var source := part.get_active_material(i) as StandardMaterial3D
			if not source or not source.albedo_texture or not is_paint(source.resource_name,key):
				continue
			var cache_key := [source,key,variant]
			if not shared_coats.has(cache_key):
				var replacement := ShaderMaterial.new()
				replacement.resource_name = source.resource_name+" | colour "+str(variant)
				replacement.shader = COAT
				replacement.set_shader_parameter("coat_texture",source.albedo_texture)
				replacement.set_shader_parameter("texture_factor",source.albedo_color)
				replacement.set_shader_parameter("reference_pigment",palette[0])
				replacement.set_shader_parameter("target_pigment",palette[variant])
				replacement.set_shader_parameter("coat_roughness",source.roughness)
				replacement.set_shader_parameter("coat_metal",source.metallic)
				replacement.set_shader_parameter("coat_specular",source.metallic_specular)
				replacement.set_shader_parameter("coat_clear",source.clearcoat if source.clearcoat_enabled else 0.0)
				replacement.set_shader_parameter("coat_gloss_roughness",source.clearcoat_roughness)
				shared_coats[cache_key] = replacement
			part.set_surface_override_material(i,shared_coats[cache_key])
			changed += 1
	return changed
