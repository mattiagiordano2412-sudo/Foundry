shader_type sky;

uniform sampler2D sky_from : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D sky_to : source_color, filter_linear_mipmap, repeat_enable;
uniform vec2 yaw_u = vec2(0.0);
uniform float blend_value : hint_range(0.0, 1.0) = 0.0;
uniform float weather_amount = 0.0;
uniform float weather_dark = 0.0;
uniform float weather_haze = 0.0;
uniform float weather_flash = 0.0;
uniform vec2 weather_advection = vec2(0.0);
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
		a=mix(a,gray,opaque*(.68+dense*.31));
		vec3 veil=mix(vec3(.64,.72,.75),vec3(.097,.142,.206),weather_dark);
		a=mix(a,veil,horizon*weather_haze*.68);
	}
	COLOR=a+vec3(.48,.61,.8)*weather_flash;
}
