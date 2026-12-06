shader_type spatial;
render_mode cull_back, specular_schlick_ggx;
global uniform vec2 foundry_architecture_night;
varying vec3 lamp_color;
void vertex() {
	lamp_color = COLOR.rgb;
}
void fragment() {
	float night = smoothstep(0.06, 0.66, foundry_architecture_night.x);
	float mullion = smoothstep(0.45,0.49,abs(fract(UV.x*2.0)-0.5));
	// Low-fi depth cues: dark counter/sill, soft pendant, broad reflections.
	float f = fract(UV.x * 2.0);
	float low_counter = 1.0 - smoothstep(0.76, 0.80, UV.y);
	float slat = 1.0 - smoothstep(0.026, 0.075, abs(f - 0.82));
	float pendant = 1.0 - smoothstep(0.06, 0.23, distance(vec2(f,UV.y),vec2(0.44,0.28)));
	float window = (1.0 - 0.67 * mullion) * (0.32 + 0.48 * low_counter - 0.12 * slat + 0.32 * pendant);
	float w = mix(0.8,1.05,clamp(UV.y,0.0,1.0));
	ALBEDO = mix(lamp_color * 0.28, lamp_color * 0.77, night) * window;
	EMISSION = lamp_color * window * w * night * 1.03;
	ROUGHNESS = 0.43;
}
