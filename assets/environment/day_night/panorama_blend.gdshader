shader_type sky;

uniform sampler2D sky_from : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D storm_panorama : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D sky_to : source_color, filter_linear_mipmap, repeat_enable;
uniform vec2 yaw_u = vec2(0.0);
uniform float blend_value : hint_range(0.0, 1.0) = 0.0;
uniform float weather_amount = 0.0;
uniform bool painted_island = false;
uniform float weather_dark = 0.0;
uniform float weather_haze = 0.0;
uniform float weather_flash = 0.0;
uniform vec2 weather_advection = vec2(0.0);
uniform vec4 art_horizon : source_color = vec4(.85,.89,1.,1.);
uniform float coastal_palette : hint_range(0.,1.) = 0.;
uniform float art_blue = 0.0;
uniform vec3 art_solar = vec3(.2,.8,.2);
uniform vec3 weather_sun = vec3(.2,.8,.2);

float cloud_hash(vec2 p) {
	return fract(sin(dot(mod(p,97.),vec2(83.81,71.34)))*43758.5453);
}
float cloud_noise(vec2 p) {
	vec2 i=floor(p);
	vec2 f=fract(p);
	f=f*f*(3.-2.*f);
	return mix(mix(cloud_hash(i),cloud_hash(i+vec2(1.,0.)),f.x),
		mix(cloud_hash(i+vec2(0.,1.)),cloud_hash(i+vec2(1.,1.)),f.x),f.y);
}

void sky() {
	vec3 d=normalize(EYEDIR);
	float u=atan(d.x,-d.z)/TAU+.5;
	float v=clamp(.5-asin(clamp(d.y,-1.,1.))/PI,.0005,.9995);
	vec3 a=texture(sky_from,vec2(u+yaw_u.x,v)).rgb;
	if (blend_value>.0001) {
		a=mix(a,texture(sky_to,vec2(u+yaw_u.y,v)).rgb,blend_value);
	}
	// Graded horizon area preserves the panorama and silhouettes. Its
	// contribution disappears under dense fronts and follows the actual sun.
	float open_air=1.-smoothstep(.15,.80,weather_amount);
	float horizon_grade=exp(-pow((d.y-.018)*4.3,2.))*smoothstep(-.23,-.025,d.y);
	float sun_falloff=pow(max(0.,dot(d,normalize(art_solar))),11.);
	float near_dusk=1.-smoothstep(.05,.52,abs(art_solar.y));
	vec3 lifted=art_horizon.rgb*mix(.61,.24,art_blue);
	a=mix(a,lifted,horizon_grade*open_air*(.16+.06*art_blue));
	a+=vec3(.18,.091,.028)*sun_falloff*near_dusk*open_air*(1.-art_blue*.94);
	if (painted_island) {
		float toward_key=dot(d,normalize(art_solar));
		float sunlight=(1.-smoothstep(.66,.93,art_blue))*open_air*smoothstep(-.04,.025,art_solar.y);
		float face=smoothstep(.99930,.99978,toward_key);
		float haze=pow(max(0.,toward_key),31.);
		a+=vec3(.62,.27,.078)*haze*sunlight*.43;
		a=mix(a,vec3(1.,.94,.72)*1.44,face*sunlight);
	}
	if (coastal_palette>.001) {
		float blue_hour=mix(.26,.65,art_blue);
		float elevation=smoothstep(-.05,.8,d.y);
		vec3 afternoon=mix(vec3(.69,.45,.32),vec3(.18,.48,.78),elevation);
		vec3 late=mix(vec3(.39,.20,.43),vec3(.115,.08,.32),elevation);
		vec3 grade=mix(afternoon,late,art_blue);
		a=mix(a,a*.72+grade*.37,coastal_palette*blue_hour*open_air);
	}
	if (weather_amount>.10 && d.y>-.12) {
		vec2 p=d.xz/max(.16,d.y+.20)*1.62+weather_advection;
		float texture_cloud=cloud_noise(p)*.65+cloud_noise(p*2.7+vec2(2.6,-1.7))*.25+cloud_noise(p*6.2)*.10;
		float limit=mix(.81,.23,weather_amount);
		float filled=smoothstep(limit-.16,limit+.16,texture_cloud);
		float horizon=1.-smoothstep(.04,.42,d.y);
		float opaque=filled*smoothstep(-.10,.11,d.y);
		float dense=smoothstep(.33,1.,weather_amount);
		vec3 gray=mix(vec3(.75,.80,.85),vec3(.22,.25,.30),dense*.80+texture_cloud*.10);
		float sun_near=pow(max(0.,dot(d,normalize(weather_sun))),4.5)*(1.-weather_dark);
		gray+=vec3(.36,.29,.20)*sun_near*(1.-dense*.62);
		gray=mix(gray,vec3(.053,.073,.115),weather_dark*.87);
		if (painted_island) {
			float front_weight=smoothstep(.22,.85,weather_amount)*smoothstep(-.095,.18,d.y);
			vec3 cells=texture(storm_panorama,vec2(u+.083+weather_advection.x*.074,v)).rgb;
			cells=mix(cells,cells*vec3(.34,.38,.55),weather_dark*.87);
			a=mix(a,cells,front_weight*(.56+.42*dense));
			a=mix(a,gray,opaque*(.15+.34*dense));
		} else {
			a=mix(a,gray,opaque*(.68+dense*.31));
		}
		vec3 veil=mix(vec3(.64,.72,.75),vec3(.097,.142,.206),weather_dark);
		a=mix(a,veil,horizon*weather_haze*.68);
	}
	COLOR=a+vec3(.48,.61,.8)*weather_flash;
}
