global uniform vec2 foundry_architecture_night;
global uniform sampler2D foundry_lantern_spill : filter_linear, repeat_disable;
global uniform float foundry_lantern_map_enabled;

vec3 foundry_lantern(vec3 point) {
	if (foundry_lantern_map_enabled < .5 || foundry_architecture_night.x < .02) {
		return vec3(0.);
	}
	vec2 uv = (point.xz + vec2(2048.,1792.)) / vec2(4096.,3584.);
	if (any(lessThan(uv,vec2(0.))) || any(greaterThan(uv,vec2(1.)))) {
		return vec3(0.);
	}
	vec2 sample_light = texture(foundry_lantern_spill, uv).rg;
	float from_ground = point.y - (sample_light.g * 128. - 4.);
	float height_weight = 1. - smoothstep(.5,7.3,abs(from_ground-.5));
	return vec3(1.,.61,.27) * pow(sample_light.r,.82) * height_weight * 1.37 * foundry_architecture_night.x;
}
