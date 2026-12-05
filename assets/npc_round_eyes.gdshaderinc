// Circles drawn on the skinned head in rest space, in front of the centreline.
vec2 npc_eye_coverage(vec3 rest, float head_width) {
	vec2 offset = vec2((abs(rest.x) - .112) * head_width, rest.y - 1.454);
	float distance_to_center = length(offset);
	float edge = clamp(fwidth(distance_to_center), .001, .013);
	float front = smoothstep(.125, .181, rest.z);
	float rim = 1.0 - smoothstep(.057 - edge, .057 + edge, distance_to_center);
	float sclera = 1.0 - smoothstep(.052 - edge, .052 + edge, distance_to_center);
	return vec2(rim, sclera) * front;
}

vec3 npc_eye_albedo(vec3 skin_color, vec2 coverage) {
	vec3 rim = mix(skin_color, vec3(.24, .28, .32), .54);
	return mix(mix(skin_color, rim, coverage.x), vec3(.98, .99, 1.0), coverage.y);
}
