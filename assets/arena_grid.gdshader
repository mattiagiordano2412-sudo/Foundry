shader_type spatial;

varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float grid(vec2 q) {
	vec2 w = fwidth(q);
	vec2 span = abs(fract(q - 0.5) - 0.5) / max(w, vec2(0.0001));
	return 1.0 - min(min(span.x, span.y), 1.0);
}

void fragment() {
	vec2 xz = world.xz;
	float detail = 1.0 - smoothstep(0.075, 0.22, max(fwidth(xz.x), fwidth(xz.y)));
	float small = grid(xz) * 0.13 * detail;
	float large = grid(xz / 5.0) * 0.23 * (0.25 + 0.75 * detail);
	float stripe = max(1.0-smoothstep(0.024, 0.065, abs(abs(xz.x)-22.5)),
		1.0-smoothstep(0.024, 0.065, abs(abs(xz.y)-22.5)));
	float circle = 1.0-smoothstep(0.018, 0.062, abs(length(xz)-3.4));
	vec3 base = vec3(0.265, 0.300, 0.327);
	base = mix(base,vec3(0.065,0.091,0.108),max(small,large));
	base = mix(base,vec3(0.67,0.44,0.23), max(stripe,circle)*0.46);
	ALBEDO = base;
	ROUGHNESS = 0.90;
}
