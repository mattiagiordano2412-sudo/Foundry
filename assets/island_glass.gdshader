shader_type spatial;
render_mode specular_schlick_ggx;

uniform vec4 tint : source_color;
uniform bool facade_lines = false;
varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 face = abs((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec2 facade = vec2(face.x > face.z ? world.z : world.x, world.y);
	vec2 pane = floor(vec2(facade.x * 0.57, facade.y * 0.43));
	float tone = fract(sin(dot(pane, vec2(23.6, 74.2))) * 12719.31);
	float facing = max(dot(NORMAL, VIEW), 0.0);
	float sky = pow(1.0 - facing, 1.6);
	float slope = smoothstep(-8.0, 27.0, facade.y);
	ALBEDO = tint.rgb * (0.65 + tone * 0.24 + 0.32 * slope);
	ALBEDO = mix(ALBEDO, vec3(0.19, 0.49, 0.68), 0.22 * sky + 0.11 * slope);
	if (facade_lines) {
		vec2 repeat_pane = fract(facade * vec2(0.57, 0.43));
		float seam = max(1.0 - smoothstep(0.012, 0.040, repeat_pane.x),
			1.0 - smoothstep(0.016, 0.048, repeat_pane.y));
		ALBEDO = mix(ALBEDO, vec3(0.25, 0.33, 0.38), seam * 0.68);
	}
	ROUGHNESS = 0.27;
	SPECULAR = 0.62;
}
