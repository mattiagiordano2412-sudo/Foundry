shader_type spatial;
render_mode cull_disabled;

varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float falling = world.y + TIME * 3.1;
	float filaments = sin(world.x * 6.7 + cos(falling * 1.1) * 0.45);
	float bubbles = sin(world.x * 2.4 + falling * 3.6) * sin(world.x * 7.01 - falling * 5.2);
	float gloss = smoothstep(0.4, 0.95, filaments + bubbles * 0.3);
	ALBEDO = mix(vec3(0.055, 0.57, 0.76), vec3(0.50, 0.85, 0.94), gloss * 0.86);
	ROUGHNESS = 0.4;
}
