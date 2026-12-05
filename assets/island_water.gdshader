shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;

global uniform vec4 foundry_weather_surface;
global uniform vec4 foundry_weather_wind;
global uniform vec2 foundry_architecture_night;
global uniform vec4 foundry_airlight_key;
global uniform vec4 foundry_airlight_color;

uniform vec4 teal : source_color = vec4(0.06, 0.61, 0.70, 1.0);
uniform vec4 deep : source_color = vec4(0.02, 0.30, 0.53, 1.0);
uniform float tiling = 0.38;
uniform float deep_mix = 0.42;
uniform float shelf_depth = 0.79;
uniform bool lite = false;
uniform bool use_bathymetry = false;
uniform bool lake_depth_uv = false;
uniform sampler2D bathymetry : filter_linear, repeat_disable;
uniform sampler2D terrain_detail : repeat_enable, filter_linear_mipmap;
uniform vec2 terrain_origin = vec2(-220.0, -199.0);
uniform vec2 terrain_span = vec2(441.6, 400.8);
varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = world.xz * tiling;
	vec4 surface_detail = texture(terrain_detail,world.xz*.107+vec2(TIME*.035,-TIME*.018));
	float glints = 0.0;
	if (!lite) {
		float ripple_a = p.x * 0.65 + p.y * 1.2 + sin(p.x * 0.91 - TIME * 0.42) * 1.15 + TIME * 1.05 + surface_detail.g*.70;
		float ripple_b = p.x * 1.37 - p.y * 0.39 + sin(p.y * 1.65 + TIME * 0.56) * 0.91 - TIME * 0.77 + surface_detail.r*.58;
		float distance_fade = 1.0 - smoothstep(25.0, 170.0, distance(CAMERA_POSITION_WORLD, world));
		vec2 slope = vec2(cos(ripple_a), cos(ripple_b));
		NORMAL = normalize(NORMAL + (TANGENT * slope.x + BINORMAL * slope.y) * mix(0.022, 0.12, distance_fade));
		glints = smoothstep(0.70, 0.98, sin(ripple_a) * sin(ripple_b)) * mix(0.045, 0.23, distance_fade);
	}
	float drift = sin(p.x * 0.18 + sin(p.y * 0.22)) * sin(p.y * 0.13);
	float depth = clamp(deep_mix + drift * 0.16, 0.0, 1.0);
	float foam = 0.0;
	if (lake_depth_uv) {
		depth = smoothstep(0.06, shelf_depth, UV2.x);
	} else if (use_bathymetry) {
		vec2 shore_uv = (world.xz - terrain_origin) / terrain_span;
		float floor_y = -5.0;
		if (all(greaterThanEqual(shore_uv, vec2(0.0))) && all(lessThanEqual(shore_uv, vec2(1.0)))) {
			floor_y = texture(bathymetry, shore_uv).r;
		}
		float water_depth = world.y - floor_y;
		depth = smoothstep(0.13, shelf_depth, water_depth);
		float surf = sin(water_depth * 31.0 - TIME * 1.24 + drift * 4.0 + surface_detail.a * 2.4);
		float wash = 1.0 - smoothstep(0.18, 0.62, water_depth);
		float lacing = smoothstep(.44,.67,surface_detail.b);
		foam = max(smoothstep(0.46, 0.94, surf)*wash, wash*lacing*.55);
	}
	float horizon = pow(1.0 - max(dot(VIEW, NORMAL), 0.0), 5.0);
	ALBEDO = mix(teal.rgb, deep.rgb, depth * 0.92);
	ALBEDO *= 1.0 + drift * mix(.115,.065,depth) + (surface_detail.g-.5)*mix(.19,.035,depth);
	ALBEDO = mix(ALBEDO, vec3(0.48, 0.72, 0.85), horizon * 0.28);
	ALBEDO = mix(ALBEDO, vec3(0.65, 0.93, 0.98), glints);
	// A shallow warm shelf and long slim bands read from the harbor,
	// without screen-space reflection passes on mobile.
	float harbor=1.0-smoothstep(.35,1.04,length((world.xz-vec2(1510.,1162.))/vec2(198.,229.)));
	float light_edge=smoothstep(.40,.93,sin(world.x*.21+world.z*.45-TIME*.9+sin(world.z*.31)*.72));
	float gaps=smoothstep(.18,.86,sin(world.x*.10-world.z*.44+TIME*.23));
	float sunlit=1.0-foundry_architecture_night.x;
	vec3 bay=mix(vec3(.065,.55,.64),vec3(.11,.77,.71),1.-depth);
	ALBEDO=mix(ALBEDO,bay,harbor*.26*(.43+.57*sunlit));
	vec3 shine=mix(vec3(.40,.68,.78),vec3(.63,.91,.92),sunlit);
	ALBEDO=mix(ALBEDO,shine,harbor*light_edge*gaps*(.07+.21*horizon));
	// Analytic reflected key: a broad, chopped path over oriented waves.
	// Does not need screen-space sampling or a second camera on iPhone.
	vec3 up_glint = normalize(vec3(sin(p.x*.87+p.y*.55+TIME*.86)*.116,1.,cos(p.y*1.04-p.x*.28-TIME*.72)*.119));
	vec3 reflected_key=reflect(-normalize(foundry_airlight_key.xyz),up_glint);
	vec3 to_camera=normalize(CAMERA_POSITION_WORLD-world);
	float key_facing=max(0.,dot(reflected_key,to_camera));
	float split_wave=smoothstep(.25,.79,.5+.5*sin(p.y*.82+p.x*.16+surface_detail.g*2.35+TIME*.68));
	float distance_flicker=1.-smoothstep(80.,290.,length(CAMERA_POSITION_WORLD-world));
	float key_strength=clamp(foundry_airlight_key.w,0.,1.4);
	float low_sun=1.-smoothstep(.20,.76,foundry_airlight_key.y);
	float stream=(smoothstep(.845,.981,key_facing)*.39+smoothstep(.973,.998,key_facing)*.49)*split_wave*(.20+.80*low_sun);
	stream*=key_strength*(.52+.48*distance_flicker)*(1.-foundry_weather_surface.z*.48)*(1.-foam*.63);
	vec3 reflect_tone=mix(vec3(.51,.84,.96),foundry_airlight_color.rgb,low_sun*.74);
	reflect_tone=mix(reflect_tone,vec3(.54,.55,.88),foundry_airlight_color.a*.74);
	ALBEDO=mix(ALBEDO,reflect_tone,clamp(stream,0.,.70));
	EMISSION=reflect_tone*stream*.22;
	ALBEDO = mix(ALBEDO, vec3(0.90, 0.97, 0.98), foam * 0.91);
	float rain=foundry_weather_surface.z;
	float gust=foundry_weather_wind.z;
	if (gust>.31) {
		float gust_ripple=sin(dot(world.xz,foundry_weather_wind.xy)*3.1 + foundry_weather_wind.w*6.8);
		ALBEDO+=vec3(.075,.107,.116)*smoothstep(.46,1.,gust)*max(0.,gust_ripple)*(1.-foam*.82);
	}
	if (lake_depth_uv) {
		ALBEDO *= mix(0.83,1.0,smoothstep(.04,.44,UV2.x));
	}
	if (rain>.02) {
		float turbulence=sin(world.x*3.1+foundry_weather_surface.a*5.2)*sin(world.z*5.3-foundry_weather_surface.a*4.4);
		ALBEDO=mix(ALBEDO,ALBEDO*.72+vec3(.035,.056,.076),rain*.58);
		ALBEDO+=vec3(.035,.051,.056)*max(0.,turbulence)*rain;
	}
	ROUGHNESS = .29+rain*.14;
	SPECULAR = .58-rain*.08;
}
