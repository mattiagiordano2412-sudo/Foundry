shader_type sky;

uniform sampler2D sky_from : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D sky_to : source_color, filter_linear_mipmap, repeat_enable;
uniform vec2 yaw_u = vec2(0.0);
uniform float blend_value : hint_range(0.0, 1.0) = 0.0;

void sky() {
	vec3 d = normalize(EYEDIR);
	float u = atan(d.x, -d.z) / TAU + .5;
	float v = clamp(.5 - asin(clamp(d.y, -1.0, 1.0)) / PI, .0005, .9995);
	vec3 a = texture(sky_from, vec2(u + yaw_u.x, v)).rgb;
	if (blend_value < 0.0001) {
		COLOR = a;
	} else {
		vec3 b = texture(sky_to, vec2(u + yaw_u.y, v)).rgb;
		COLOR = mix(a, b, blend_value);
	}
}
