shader_type spatial;
render_mode cull_disabled, diffuse_burley;
#include "res://assets/weather/surface.gdshaderinc"
uniform vec4 base_color : source_color;
uniform sampler2D finish_detail : source_color, repeat_enable, filter_linear_mipmap;
uniform vec2 uv_scale = vec2(1.);
uniform vec2 uv_offset = vec2(0.);
uniform bool patterned = false;
uniform float absorbency=.67;
uniform float dry_roughness=.91;
varying vec3 world;
varying float upness;

void vertex() {
	world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	upness=abs(normalize(MODEL_NORMAL_MATRIX*NORMAL).y);
}

void fragment() {
	vec3 dry=base_color.rgb;
	if (patterned) {
		dry*=texture(finish_detail,UV*uv_scale+uv_offset).rgb;
	}
	ALBEDO=dry;
	ROUGHNESS=dry_roughness;
	SPECULAR=.26;
	wx_ground(world,upness,absorbency,abs(dot(normalize(NORMAL),normalize(VIEW))),ALBEDO,ROUGHNESS,SPECULAR);
}
