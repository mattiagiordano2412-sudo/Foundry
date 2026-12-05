global uniform vec4 foundry_weather_surface;
global uniform float foundry_weather_snowline;

float wx_hash(vec2 p) {
	return fract(sin(dot(mod(p,127.),vec2(123.4,64.7)))*43758.5453);
}

float wx_noise(vec2 p) {
	vec2 i=floor(p);
	vec2 f=fract(p);
	f=f*f*(3.-2.*f);
	return mix(mix(wx_hash(i),wx_hash(i+vec2(1.,0.)),f.x),
		mix(wx_hash(i+vec2(0.,1.)),wx_hash(i+vec2(1.,1.)),f.x),f.y);
}

// R=moisture; G=snow cover; B=liquid rainfall; A=simulation time.
void wx_ground(vec3 p, float up, float porosity, float facing, inout vec3 albedo, inout float roughness, inout float specular) {
	float wet=foundry_weather_surface.x;
	float frost=foundry_weather_surface.y*smoothstep(foundry_weather_snowline-8.,foundry_weather_snowline+19.,p.y);
	if (wet<.005 && frost<.005) {
		return;
	}
	float grain=wx_noise(p.xz*.87);
	float rim=wx_noise(p.xz*.29+vec2(4.2,9.3));
	float basin=smoothstep(.57,.74,rim*.68+grain*.32)*smoothstep(.24,.80,wet)*up*porosity;
	float sheen=pow(max(0.,1.-facing),3.0);
	vec3 soaked=albedo*mix(vec3(.79,.81,.82),vec3(.59,.65,.71),porosity*.83);
	albedo=mix(albedo,soaked,wet);
	albedo=mix(albedo,vec3(.32,.44,.55),basin*(.19+sheen*.54));
	if (basin>.03 && foundry_weather_surface.z>.024) {
		vec2 block=p.xz*1.67;
		vec2 id=floor(block);
		float phase=wx_hash(id);
		vec2 ripple_c=vec2(.35+.26*phase,.37+.22*wx_hash(id.yx));
		float distance_c=length(fract(block)-ripple_c);
		float run=fract(foundry_weather_surface.a*(1.12+phase*.70)+phase);
		float oscillation=1.-smoothstep(.012,.061,abs(distance_c-run*.47));
		albedo+=vec3(.115,.155,.17)*oscillation*basin*foundry_weather_surface.z*(1.-run)*smoothstep(.20,.85,sheen+.13);
	}
	roughness=mix(roughness,mix(.45,.16,basin),wet*(.50+porosity*.40));
	specular=mix(specular,.55,wet*.57+basin*.25);
	float cover=clamp(frost*(.52+.58*smoothstep(.16,.88,grain))*smoothstep(.25,.79,up),0.,.97);
	cover*=mix(1.,.72,porosity);
	albedo=mix(albedo,mix(vec3(.64,.73,.77),vec3(.88,.90,.91),grain*.82),cover);
	roughness=mix(roughness,.87,cover);
	specular=mix(specular,.29,cover);
}
