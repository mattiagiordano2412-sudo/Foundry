shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;
#include "res://assets/world_art_lanterns.gdshaderinc"
uniform sampler2D finish_detail : source_color, repeat_enable, filter_linear_mipmap;
varying vec3 world;
void vertex() { world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz; }
void fragment() {
	vec3 tile=texture(finish_detail,UV).rgb;
	vec2 joint=abs(fract(UV*vec2(1.15,.88))-.5);
	float mortar=smoothstep(.46,.496,max(joint.x,joint.y));
	ALBEDO=mix(tile*COLOR.rgb,COLOR.rgb*.60,mortar*.42);
	ROUGHNESS=.79;
	SPECULAR=.25;
	EMISSION=foundry_lantern(world)*.49;
}
