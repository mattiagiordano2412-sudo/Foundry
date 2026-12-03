shader_type spatial;
render_mode unshaded, fog_disabled;

uniform float threat = 0.0;

void fragment() {
	// Use rasterized depth so skinned vertices match the scene's depth buffer.
	vec4 view = INV_PROJECTION_MATRIX * vec4(vec3(SCREEN_UV, FRAGCOORD.z) * 2.0 - 1.0, 1.0);
	float packed_depth = floor(clamp(-view.z / view.w * 1000.0, 0.0, 65535.0));
	ALBEDO = vec3(floor(packed_depth / 256.0) / 255.0, mod(packed_depth, 256.0) / 255.0, threat);
}
