shader_type spatial;
render_mode diffuse_burley;

varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = world.xz;
	float spread = sin(p.x * 0.39 + sin(p.y * 0.31)) * sin(p.y * 0.57 - p.x * 0.18);
	float grain = sin(p.x * 32.0) * sin(p.y * 31.7);
	ALBEDO = pow(COLOR.rgb, vec3(1.12)) * (0.97 + spread * 0.052 + grain * 0.024);
	ROUGHNESS = 0.96;
}
