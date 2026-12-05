shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D coat_texture : source_color, filter_linear_mipmap, repeat_enable;
uniform vec4 reference_pigment : source_color = vec4(1.0);
uniform vec4 target_pigment : source_color = vec4(1.0);
uniform vec4 texture_factor : source_color = vec4(1.0);
uniform float coat_roughness = 0.50;
uniform float coat_metal = 0.16;
uniform float coat_specular = 0.45;
uniform float coat_clear = 0.23;
uniform float coat_gloss_roughness = 0.33;

void fragment() {
	vec3 painted = texture(coat_texture, UV).rgb * texture_factor.rgb;
	const vec3 luma = vec3(0.2126, 0.7152, 0.0722);
	float brightness = clamp(dot(painted, luma) / max(dot(reference_pigment.rgb, luma), 0.025), 0.14, 3.0);
	vec3 grain = painted - reference_pigment.rgb * brightness;
	// Re-grade only the pigment: keep the light/dark finish and the small badge art.
	ALBEDO = clamp(target_pigment.rgb * brightness + grain * 0.82, vec3(0.0), vec3(1.0));
	ROUGHNESS = coat_roughness;
	METALLIC = coat_metal;
	SPECULAR = coat_specular;
	CLEARCOAT = coat_clear;
	CLEARCOAT_ROUGHNESS = coat_gloss_roughness;
}
