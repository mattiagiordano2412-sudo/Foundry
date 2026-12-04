shader_type spatial;
render_mode diffuse_burley;

uniform sampler2D terrain_detail : repeat_enable, filter_linear_mipmap;

varying vec3 world;
varying float upness;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	upness = abs(normalize(MODEL_NORMAL_MATRIX * NORMAL).y);
}

void fragment() {
	vec2 p = world.xz;
	vec4 material = texture(terrain_detail, (p + world.y * vec2(0.11, 0.26)) * 0.145);
	float macro_shape = sin(p.x * 0.17 + sin(p.y * 0.21)) * cos(p.y * 0.28 + p.x * 0.08);
	float plant_mask = smoothstep(0.008, 0.095, COLOR.g - COLOR.r);
	float beach_mask = smoothstep(0.07, 0.18, COLOR.r - COLOR.g) * smoothstep(0.46, 0.66, COLOR.r) * (1.0-smoothstep(2.3, 5.2, world.y));
	float rock_mask = max(1.0 - smoothstep(0.65, 0.89, upness), smoothstep(55.0, 122.0, world.y));
	float relief = mix(mix(material.r, material.g, plant_mask), material.b, rock_mask);
	relief = mix(relief, material.a, beach_mask);
	vec3 pigment = pow(COLOR.rgb, vec3(1.14));
	vec3 variation = mix(vec3(0.79, 0.79, 0.72), vec3(1.15, 1.18, 1.12), relief);
	variation = mix(variation, vec3(.91+(relief-.5)*.23), beach_mask);
	ALBEDO = pigment * variation * (1.0 + macro_shape * (0.03 + plant_mask * 0.10));
	ROUGHNESS = 0.87 + material.r * 0.12;
	SPECULAR = 0.22;
}
