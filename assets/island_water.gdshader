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

// x = distance from the quay face; y = distance along that face.
vec2 quay_project(vec2 p, vec2 a, vec2 b, float start_m) {
	vec2 axis=b-a;
	float u=clamp(dot(p-a,axis)/dot(axis,axis),0.,1.);
	return vec2(length(p-(a+axis*u)),start_m+u*length(axis));
}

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
	float water_depth = 8.0;
	if (lake_depth_uv) {
		depth = smoothstep(0.06, shelf_depth, UV2.x);
	} else if (use_bathymetry) {
		vec2 shore_uv = (world.xz - terrain_origin) / terrain_span;
		float floor_y = -5.0;
		if (all(greaterThanEqual(shore_uv, vec2(0.0))) && all(lessThanEqual(shore_uv, vec2(1.0)))) {
			floor_y = texture(bathymetry, shore_uv).r;
		}
		water_depth = world.y - floor_y;
		depth = smoothstep(0.13, shelf_depth, water_depth);
		float surf = sin(water_depth * 31.0 - TIME * 1.24 + drift * 4.0 + surface_detail.a * 2.4);
		float near_eye = 1.0 - smoothstep(45.,290.,length(CAMERA_POSITION_WORLD-world));
		float wash = (1.0-smoothstep(.14,.55,water_depth))*near_eye;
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
	float night_gain=foundry_architecture_night.x;
	if (use_bathymetry) {
		float blue_edge=mix(.09,.26,horizon);
		vec3 open_sea=mix(vec3(.023,.32,.49),vec3(.075,.62,.65),1.-depth);
		vec3 violet_sea=mix(vec3(.054,.055,.23),vec3(.16,.14,.40),blue_edge);
		ALBEDO=mix(ALBEDO,mix(open_sea,violet_sea,night_gain*.86),.70);
	}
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
	// Lido has its own near-shore optical character: turquoise at the sunlit
	// shelf, blue as it falls away. Leave distant sea and lakes unchanged.
	float seaside81=0.;
	if (use_bathymetry && !lake_depth_uv) {
		seaside81=1.-smoothstep(.30,1.08,length((world.xz-vec2(-132.,-1066.))/vec2(407.,209.)));
		seaside81*=1.-smoothstep(-965.,-904.,world.z);
		if (seaside81>.01) {
			float day_coast=1.-smoothstep(.15,.83,night_gain);
			vec3 shelf81=mix(vec3(.027,.48,.60),vec3(.11,.76,.72),1.-depth);
			float gold81=low_sun*(1.-foam*.52);
			ALBEDO=mix(ALBEDO,shelf81,seaside81*day_coast*(.45+.22*(1.-depth)));
			float albedo_specks=smoothstep(.70,.94,sin(p.x*.44+p.y*1.35+surface_detail.b*.61+TIME*.68));
			EMISSION+=shelf81*seaside81*day_coast*(.083+.098*(1.-depth)+albedo_specks*.065*gold81);
		}
	}

	// The modern quay is a separate water treatment. Three authored segments
	// approximate the existing curved seawall: no extra camera or SSR on iOS.
	if (!lake_depth_uv && harbor>.02) {
		vec2 sun_a=quay_project(world.xz,vec2(1395.,1175.),vec2(1410.,1145.),0.);
		vec2 sun_b=quay_project(world.xz,vec2(1410.,1145.),vec2(1457.,1107.),33.5);
		vec2 sun_c=quay_project(world.xz,vec2(1457.,1107.),vec2(1502.,1095.),94.);
		vec2 sun_d=quay_project(world.xz,vec2(1502.,1095.),vec2(1547.,1088.),140.5);
		vec2 sun_e=quay_project(world.xz,vec2(1547.,1088.),vec2(1574.,1048.),186.);
		vec2 bank_coords=sun_a;
		if (sun_b.x<bank_coords.x) { bank_coords=sun_b; }
		if (sun_c.x<bank_coords.x) { bank_coords=sun_c; }
		if (sun_d.x<bank_coords.x) { bank_coords=sun_d; }
		if (sun_e.x<bank_coords.x) { bank_coords=sun_e; }
		float near_bank=(1.-smoothstep(19.,194.,bank_coords.x))*harbor;
		float empty_sky=foundry_architecture_night.x;
		vec3 daylight=mix(vec3(.074,.57,.65),vec3(.105,.69,.70),1.-depth);
		vec3 afterdark=mix(vec3(.057,.048,.253),vec3(.109,.13,.34),1.-depth);
		ALBEDO=mix(ALBEDO,mix(daylight,afterdark,empty_sky),near_bank*.67);
		// Separate amber lanes follow the occupied quay, with a second
		// handful of longer paths under the lit upper floors. Foamy shallows
		// inhibit the reflected color and no band is painted onto dry ground.
		float view_shear=clamp(dot(to_camera.xz,normalize(vec2(.86,-.51))),-.55,.55);
		float twist=sin(bank_coords.x*.52+bank_coords.y*.033+TIME*1.14)*(.53+.013*bank_coords.x);
		float along=bank_coords.y+twist+view_shear*bank_coords.x*.12;
		float lamp_id=floor(along/9.7);
		float lamp_tone=fract(sin(lamp_id*17.78+21.4)*34215.17);
		float cadence=fract(sin(lamp_id*37.77+74.22)*23715.17);
		float distance_from_lamp=abs(fract(along/9.7)-mix(.28,.71,cadence));
		float beam=1.-smoothstep(mix(.033,.077,cadence),mix(.142,.242,lamp_tone)+bank_coords.x*.00057,distance_from_lamp);
		float wave_a=.5+.5*sin(bank_coords.x*1.51+lamp_id*1.72+TIME*1.19+surface_detail.g*2.83);
		float wave_b=.5+.5*sin(bank_coords.x*.45+bank_coords.y*.13-TIME*.76+cadence*3.9);
		float broken=.23+.77*smoothstep(.28,.78,wave_a*.51+wave_b*.32+surface_detail.b*.17);
		float falloff=1.-smoothstep(mix(8.,23.,cadence),mix(56.,174.,lamp_tone),bank_coords.x);
		float reflection_burst=smoothstep(.03,.77,.5+.5*sin(bank_coords.x*.115+lamp_id*.84+surface_detail.g*2.9-TIME*.32));
		float chain=beam*broken*falloff*near_bank*empty_sky*(1.-foam*.82)
			*(.38+.69*lamp_tone)*(.57+.43*reflection_burst)*smoothstep(.06,.48,water_depth);
		float building_id=floor((along+7.)/35.);
		float shift=sin(building_id*2.7653)*.17;
		float city_column=1.-smoothstep(.07,.25,abs(fract((along+7.)/35.)-.5+shift));
		float tower_reflect=city_column*(.29+.71*smoothstep(.33,.86,wave_b))*falloff*near_bank*empty_sky*(1.-foam)*.25;
		vec3 gold=mix(vec3(.97,.43,.20),vec3(1.,.79,.49),surface_detail.r);
		vec3 rose=mix(vec3(.36,.43,.76),vec3(.82,.59,.56),lamp_tone);
		ALBEDO=mix(ALBEDO,gold,chain*.58);
		EMISSION+=gold*chain*1.12+rose*tower_reflect;

	}
	// The larger Marina basin reads as one blue body rather than a gray outer
	// sheet with an abrupt turquoise stripe on the seawall. The shoulders of
	// the bay use a continuous bathymetric tint; open sea and lakes are unchanged.
	if (use_bathymetry && !lake_depth_uv) {
		vec2 chart=(world.xz-vec2(1552.,1270.))/vec2(455.,340.);
		float gulf=1.-smoothstep(.20,1.05,length(chart));
		float rain=foundry_weather_surface.z;
		float blue_hour=mix(0.,1.,smoothstep(.11,.88,night_gain));
		float sun_ribbon=max(0.,dot(normalize(vec2(to_camera.x+.0001,to_camera.z)),normalize(vec2(-.37,.93))));
		float swell=sin(world.z*.18+world.x*.13+TIME*.75)*sin(world.x*.21-TIME*.54);
		float seams=smoothstep(.22,.91,.5+.30*swell+(surface_detail.g-.5)*.24);
		vec3 shallow=vec3(.075,.73,.77);
		vec3 offshore=vec3(.043,.39,.66);
		vec3 colored=mix(shallow,offshore,smoothstep(.07,.96,depth));
		vec3 lavender=mix(vec3(.122,.094,.36),vec3(.045,.069,.235),depth);
		vec3 tone=mix(colored,lavender,blue_hour);
		float change=gulf*(1.-foam*.85)*(1.-rain*.49);
		ALBEDO=mix(ALBEDO,tone,change*(.38+.13*horizon));
		EMISSION+=tone*change*(.126+.058*seams)*mix(1.,.52,blue_hour);
		// Broken highlights are muted in rain and at high sun; do not make
		// a blanket mirrored surface or let them bleed onto dry pavement.
		float narrow=pow(max(0.,sun_ribbon),3.0)*seams*(1.-blue_hour)*low_sun;
		vec3 pearl=mix(vec3(.48,.79,.96),vec3(1.,.69,.39),low_sun*.72);
		EMISSION+=pearl*narrow*change*.19;
	}
	// Low-power reflection traces on the two other occupied shores. Extents
	// are local to the real moorings and boardwalk and never run into a lake.
	if (use_bathymetry && night_gain>.02 && harbor<.51) {
		vec2 quay = quay_project(world.xz,vec2(-1668.,-938.),vec2(-1668.,-873.),0.);
		vec2 lido = quay_project(world.xz,vec2(-459.,-1010.),vec2(-160.,-1018.),0.);
		float port_mask=1.-smoothstep(27.,115.,quay.x);
		float lido_mask=1.-smoothstep(24.,101.,lido.x);
		vec2 strand=port_mask>lido_mask ? quay:lido;
		float pool=max(port_mask,lido_mask);
		float variation=.57*sin(strand.x*.83+TIME*.78)+.42*cos(strand.x*.44-TIME*.55);
		float ladder=1.-smoothstep(.044,.109,abs(fract((strand.y+variation)/11.9)-.5));
		float broken=smoothstep(.30,.81,.5+.5*sin(strand.x*2.35+strand.y*.102+TIME*1.31));
		float reflected=ladder*broken*pool*night_gain*(1.-foam)*smoothstep(.15,.55,water_depth);
		EMISSION+=vec3(.91,.53,.27)*reflected*.34;
	}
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
		EMISSION*=1.-seaside81*rain*.46;
	}
	ROUGHNESS = .29+rain*.14;
	SPECULAR = .58-rain*.08;
}
