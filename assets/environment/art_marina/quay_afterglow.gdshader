shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;
global uniform vec2 foundry_architecture_night;
global uniform vec4 foundry_weather_surface;
uniform sampler2D finish_detail : source_color, repeat_enable, filter_linear_mipmap;
void fragment() {
	vec2 lane = UV / .35;
	float across = lane.y-10.7;
	float along = (fract(lane.x/12.0+.5)-.5)*12.;
	float fall = exp(-(.095*along*along + .061*across*across));
	float rain = foundry_weather_surface.z;
	float dark = smoothstep(.08,.72,foundry_architecture_night.x);
	vec3 grain = texture(finish_detail, UV*.86).rgb;
	vec3 base = COLOR.rgb * mix(vec3(.68,.70,.70),grain,.64);
	float seam = smoothstep(.024,.043,min(fract(lane.x*.5),1.-fract(lane.x*.5)));
	base *= mix(.86,1.,seam);
	vec3 lamp = vec3(1.,.62,.31);
	ALBEDO = base * mix(1.0,1.21,fall*dark);
	EMISSION = base * lamp * dark * (.11 + fall*(.40 + rain*.14));
	ROUGHNESS = mix(.84,.59,rain);
	SPECULAR = .35;
}
