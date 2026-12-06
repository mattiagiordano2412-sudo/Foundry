uniform sampler2D exterior_materials : source_color, filter_linear_mipmap, repeat_disable;

// Each panel has independent mirrored UVs. Keep filtered samples clear
// of neighboring swatches without needing four material textures.
vec3 exterior_grain(vec2 uv, vec2 panel) {
	vec2 mirrored = 1.0 - abs(fract(uv * .5) * 2.0 - 1.0);
	vec2 sample_uv = panel * .50 + .015 + mirrored * .47;
	return textureLod(exterior_materials, sample_uv, clamp(log2(max(length(fwidth(uv))*.40, .004)*256.0), 0.0, 4.0)).rgb;
}
