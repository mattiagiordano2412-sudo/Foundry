shader_type spatial;
render_mode cull_disabled, diffuse_burley;

#include "res://assets/weather/surface.gdshaderinc"

#include "res://assets/world_art_lanterns.gdshaderinc"

uniform vec4 base_color : source_color = vec4(.25,.25,.27,1.);
uniform sampler2D terrain_detail : repeat_enable, filter_linear_mipmap;
uniform bool dense_detail = false;
varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = world.xz;
	vec4 detail = texture(terrain_detail, p * 0.39);
	float large_patch = 0.5 + 0.5 * sin(p.x*.31 + sin(p.y*.17)) * sin(p.y*.27 + cos(p.x*.19));
	float resurfaced = smoothstep(.87,.98,sin(p.x*.114) * sin(p.y*.151 + sin(p.x*.29)));
	float age = 0.82 + detail.r * 0.27 + large_patch * 0.10 - resurfaced * 0.14;
	if (dense_detail) {
		vec4 micro = texture(terrain_detail,p*1.72+vec2(.17,.61));
		float region = .5+sin(p.x*.013+cos(p.y*.019))*sin(p.y*.019-p.x*.004)*.5;
		float sealed = smoothstep(.58,.79,detail.g*.64+large_patch*.36);
		age *= .85+.23*micro.r + .11*region;
		age *= 1.-sealed*.12;
	}
	ALBEDO = base_color.rgb * age;
	ROUGHNESS = mix(.83, .98, detail.r);
	SPECULAR = .22;
	wx_ground(world,1.,1.,abs(dot(normalize(NORMAL),normalize(VIEW))),ALBEDO,ROUGHNESS,SPECULAR);
	EMISSION += foundry_lantern(world) * (.205) * (.55 + .45 * max(ALBEDO.r, max(ALBEDO.g, ALBEDO.b)));
}
