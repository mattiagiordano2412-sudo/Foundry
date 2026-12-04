shader_type spatial;

uniform vec4 base_color : source_color;
uniform bool brick = false;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	vec2 p = UV;
	float relief;
	float hue;
	if (brick) {
		vec2 repeat = p * vec2(42.0, 29.0);
		repeat.x += mod(floor(repeat.y), 2.0) * 0.5;
		vec2 edge = min(fract(repeat), 1.0 - fract(repeat));
		relief = smoothstep(0.014, 0.070, min(edge.x, edge.y));
		hue = hash(floor(repeat));
	} else {
		float grooves = cos(p.x * 6.2831853 * 38.0);
		relief = smoothstep(-0.88, 0.32, grooves);
		hue = hash(vec2(floor(p.x * 38.0), 0.0));
	}
	float grain = hash(floor(p * vec2(1800.0, 530.0))) * 0.028;
	ALBEDO = base_color.rgb * (0.78 + relief * 0.17 + hue * 0.12 + grain);
	ROUGHNESS = brick ? 0.95 : 0.74;
}
