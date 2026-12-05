shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;

// Small stylized lake: no screen grab, refraction buffer or transparent pass.
uniform vec4 shallows : source_color = vec4(.24,.71,.64,1.0);
uniform vec4 depths : source_color = vec4(.046,.37,.53,1.0);
uniform vec4 sky_tint : source_color = vec4(.41,.70,.90,1.0);
uniform vec4 ripple_tint : source_color = vec4(.79,.88,.84,1.0);
uniform vec2 lake_center = vec2(62.1,11.75);
uniform vec2 lake_radii = vec2(8.15,5.75);
varying vec3 world;
varying vec2 lake_local;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	lake_local = VERTEX.xz;
}

void fragment() {
	// The outline and center are authored in the town's local metres;
	// using world XZ made the embedded lake entirely "shore".
	vec2 p = lake_local - lake_center;
	vec2 unit_edge = p / lake_radii;
	float angle = atan(unit_edge.y, unit_edge.x);
	float profile = 1.0 + .064*sin(angle*3.0) + .038*cos(angle*5.0);
	float shore = length(unit_edge)/profile;
	float fading = 1.0 - smoothstep(13.0,65.0,distance(CAMERA_POSITION_WORLD,world));
	float wave_a = dot(p,vec2(1.38,3.54)) + sin(p.x*.62 - TIME*.41)*.71 - TIME*1.52;
	float wave_b = dot(p,vec2(-2.51,1.31)) + cos(p.y*.59 + TIME*.27)*.73 - TIME*.83;
	vec3 rippled = normalize(vec3(cos(wave_a)*.046,1.0,cos(wave_b)*.070));
	NORMAL = normalize(mix(NORMAL,(VIEW_MATRIX*vec4(rippled,0.0)).xyz,.34+.61*fading));
	float deep_band = 1.0 - smoothstep(.40,.99,shore);
	float fresnel = pow(1.0-clamp(dot(NORMAL,VIEW),0.0,1.0),4.3);
	float tide = sin(shore*52.0 - TIME*1.34 + sin(angle*6.0)*.62);
	float wet_edge = smoothstep(.80,.98,shore) * smoothstep(.72,.99,tide);
	float highlight = smoothstep(.70,.97,sin(wave_a)*cos(wave_b));
	vec3 water = mix(shallows.rgb,depths.rgb,deep_band);
	water = mix(water,sky_tint.rgb,fresnel*.29);
	float broken_rows=sin(p.x*3.3+sin(p.y*1.35-TIME*.48)*1.12)+sin(p.x*7.9-p.y*.31);
	float painted_glint=smoothstep(.71,.95,sin(wave_a*.74))*smoothstep(.38,1.43,broken_rows);
	water = mix(water,ripple_tint.rgb,highlight*.17*fading+wet_edge*.22+painted_glint*.20*fading);
	ALBEDO = water;
	ROUGHNESS = mix(.22,.38,wet_edge);
	SPECULAR = .54;
}
