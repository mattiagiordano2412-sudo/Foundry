shader_type spatial;
render_mode cull_disabled;
#include "res://assets/finish_library.gdshaderinc"

#include "res://assets/world_art_lanterns.gdshaderinc"
#include "res://assets/world_art_coat.gdshaderinc"

uniform vec4 base_color : source_color = vec4(0.67, 0.62, 0.53, 1.0);
uniform sampler2D finish_detail : repeat_enable, filter_linear_mipmap;
uniform vec2 tile_size = vec2(1.0);
uniform float joints = 0.42;
varying vec2 world_xz;
varying vec3 world_pos;

float hash(vec2 p) {
	return fract(sin(dot(mod(p, 127.0), vec2(127.1, 311.7))) * 43758.5453);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_xz = world_pos.xz;
}

void fragment() {
	vec2 p = world_xz / tile_size;
	vec2 cell = fract(p);
	vec2 edge = min(cell, 1.0 - cell);
	float joint_edge = min(edge.x, edge.y);
	float softness = max(fwidth(joint_edge), 0.003);
	float joint = smoothstep(0.012 - softness, 0.023 + softness, joint_edge);
	float worn_bevel = smoothstep(.021, .034, joint_edge) * (1.0 - smoothstep(.045,.065,joint_edge));
	float tile = hash(floor(p));
	vec4 grain = texture(finish_detail, world_xz * .65);
	vec2 mineral_uv=world_xz*.55;
	vec4 mineral=foundry_finish(mineral_uv,1);
	float relief_fade=1.-smoothstep(18.,52.,length(CAMERA_POSITION_WORLD.xz-world_xz));
	float variation = mix(0.92, 1.10, tile) * (.97+(mineral.b-.5)*.42+(grain.r-.5)*.055);
	float relief = mix(1.0 - joints, 1.0, joint) + worn_bevel * joints * .21;
	ALBEDO = base_color.rgb * variation * relief;
	if (relief_fade > .02) {
		vec3 stone_skin = exterior_grain(world_xz*.48,vec2(1.,0.));
		ALBEDO *= 1. + (dot(stone_skin,vec3(.2126,.7152,.0722))-.77)*(relief_fade)*.31;
	}
	ROUGHNESS = mineral.a;
	NORMAL=foundry_relief_normal(normalize(NORMAL),VERTEX,mineral_uv,(mineral.rg*2.-1.)*relief_fade*.58);
	EMISSION += foundry_lantern(world_pos) * (.50) * (.55 + .45 * max(ALBEDO.r, max(ALBEDO.g, ALBEDO.b)));
}
