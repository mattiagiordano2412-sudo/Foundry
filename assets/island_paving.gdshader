shader_type spatial;
render_mode cull_disabled;

uniform vec4 base_color : source_color = vec4(0.67, 0.62, 0.53, 1.0);
uniform vec2 tile_size = vec2(1.0);
uniform float joints = 0.42;
varying vec2 world_xz;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void vertex() {
	world_xz = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	vec2 p = world_xz / tile_size;
	vec2 cell = fract(p);
	vec2 edge = min(cell, 1.0 - cell);
	float joint = smoothstep(0.008, 0.026, min(edge.x, edge.y));
	float tile = hash(floor(p));
	float grain = hash(floor(world_xz * 26.0));
	float variation = mix(0.94, 1.05, tile) * mix(0.97, 1.02, grain);
	ALBEDO = base_color.rgb * variation * mix(1.0 - joints, 1.0, joint);
	ROUGHNESS = 0.92;
}
