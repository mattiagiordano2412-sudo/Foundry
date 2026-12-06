shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

#include "res://assets/finish_library.gdshaderinc"
#include "res://assets/weather/surface.gdshaderinc"

#include "res://assets/world_art_lanterns.gdshaderinc"

uniform sampler2D finish_detail : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec4 base_color : source_color = vec4(1.);
uniform int finish_family = 1;
varying vec3 world;

void vertex() {
	world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}

void fragment() {
	vec4 paint=texture(finish_detail,UV);
	vec2 surface_uv=UV*(finish_family==2 ? vec2(1.05,.74):vec2(1.87));
	vec4 craft=foundry_finish(surface_uv,finish_family);
	float close=1.-smoothstep(20.,72.,length(CAMERA_POSITION_WORLD-world));
	vec3 n=normalize(NORMAL);
	ALBEDO=base_color.rgb*COLOR.rgb*paint.rgb*(.96+(craft.b-.5)*(.23+.14*close));
	ROUGHNESS=craft.a;
	SPECULAR=finish_family==2?.32:.27;
	NORMAL=foundry_relief_normal(n,VERTEX,surface_uv,(craft.rg*2.-1.)*close*.51);
	// The horizontal authored slabs now receive the same wet/clearing response
	// as ordinary sidewalks, without creating another material pass.
	float horizontal=smoothstep(.35,.8,abs(dot(n,normalize((VIEW_MATRIX*vec4(0.,1.,0.,0.)).xyz))));
	if (horizontal>.1) {
		wx_ground(world,1.,horizontal*.65,abs(dot(n,normalize(VIEW))),ALBEDO,ROUGHNESS,SPECULAR);
	}
	EMISSION += foundry_lantern(world) * (.24) * (.55 + .45 * max(ALBEDO.r, max(ALBEDO.g, ALBEDO.b)));
}
