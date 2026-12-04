shader_type spatial;
render_mode cull_disabled;

uniform vec4 base_color : source_color = vec4(0.67, 0.62, 0.53, 1.0);
uniform sampler2D finish_detail : repeat_enable, filter_linear_mipmap;
uniform vec2 tile_size = vec2(1.0);
uniform float joints = 0.42;
varying vec2 world_xz;

float hash(vec2 p) {
	return fract(sin(dot(mod(p, 127.0), vec2(127.1, 311.7))) * 43758.5453);
}

void vertex() {
	world_xz = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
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
	float variation = mix(0.92, 1.10, tile) * mix(0.84, 1.15, grain.r);
	float relief = mix(1.0 - joints, 1.0, joint) + worn_bevel * joints * .21;
	ALBEDO = base_color.rgb * variation * relief;
	ROUGHNESS = mix(0.70, .95, grain.g);
}
