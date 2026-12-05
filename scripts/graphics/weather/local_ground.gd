extends RefCounted

const FINISH := preload("res://assets/weather/scenery_ground.gdshader")
const HOOD_OUTSIDE := ["Sidewalk concrete","Urban asphalt","Repaired asphalt","Alley asphalt","Verges and planting beds","Pavement joints"]
static var cache := {}

static func porch_material(source: StandardMaterial3D, absorbency: float) -> ShaderMaterial:
	var key: Array=[source.get_instance_id(),absorbency]
	if not cache.has(key):
		var finish:=ShaderMaterial.new()
		finish.shader=FINISH
		finish.set_shader_parameter("base_color",source.albedo_color)
		finish.set_shader_parameter("patterned",source.albedo_texture!=null)
		if source.albedo_texture:
			finish.set_shader_parameter("finish_detail",source.albedo_texture)
		finish.set_shader_parameter("uv_scale",Vector2(source.uv1_scale.x,source.uv1_scale.y))
		finish.set_shader_parameter("uv_offset",Vector2(source.uv1_offset.x,source.uv1_offset.y))
		finish.set_shader_parameter("absorbency",absorbency)
		finish.set_shader_parameter("dry_roughness",source.roughness)
		cache[key]=finish
	return cache[key]

static func hood_kind(name_value: String) -> float:
	var label := name_value.get_slice(".",0)
	if label not in HOOD_OUTSIDE:
		return -1.
	if "asphalt" in label:
		return 1.
	return .26 if "Verges" in label else .74
