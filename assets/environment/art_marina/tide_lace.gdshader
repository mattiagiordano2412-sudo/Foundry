shader_type spatial;
render_mode cull_disabled, depth_draw_never, shadows_disabled, blend_mix;
global uniform vec2 foundry_architecture_night;
void fragment(){
	float thread=sin(UV.x*1.52-TIME*.86)+sin(UV.x*.38+UV.y*5.2+TIME*.49)*.55;
	float wave=sin(UV.y*29.-TIME*1.55+sin(UV.x*1.31)*.72);
	float wet=(1.-smoothstep(.09,.95,UV.y))*smoothstep(.11,.93,thread*.49+wave*.54);
	vec3 day=vec3(.71,.91,.92);vec3 dusk=vec3(.25,.48,.66);
	ALBEDO=mix(day,dusk,foundry_architecture_night.x);
	EMISSION=ALBEDO*.16;
	ALPHA=wet*.53;
	ROUGHNESS=.43;
}
