shader_type spatial;
render_mode cull_disabled, diffuse_burley;
uniform vec4 shadow_tone : source_color = vec4(.05,.65,.76,1.);
uniform vec4 lit_tone : source_color = vec4(.64,.94,.98,1.);
uniform bool basin = false;
uniform float run_speed = 1.0;
void fragment() {
	vec2 p=UV;
	float strands=.5+.5*sin(p.x*44.0 + sin(p.y*8.-TIME*1.1)*.52);
	float pull=sin(p.x*21. + p.y*25. - TIME*(3.3*run_speed));
	float folded=.5+.5*sin(p.x*71.+.47*sin(p.y*11.-TIME*1.25));
	float ribbons=smoothstep(.61,.91,strands*.46+folded*.36+max(0.,pull)*.18);
	float gleam=smoothstep(.60,.94,strands*.67+.25*pull+.19*folded);
	float foam=(1.-smoothstep(.02,.17,p.y))*.56+smoothstep(.69,1.,p.y)*.76;
	if(!basin){
		float flutter=.008+.010*sin(p.y*63.+TIME*2.15);
		if(p.x<flutter || p.x>1.-flutter) discard;
		foam=clamp(foam+ribbons*.52,0.,.94);
	}
	if(basin){
		vec2 r=(p-.5)*vec2(1.,.90);
		float edge=length(r);
		if(edge>.484) discard;
		float lobes=sin(atan(r.y,r.x)*8.+TIME*.28)*.013;
		float wave=sin(edge*69.-TIME*4.5+lobes*60.);
		foam=(1.-smoothstep(.27,.48,edge))*(.2+.65*smoothstep(.40,.93,wave));
		if(foam<.10) discard;
	}
	vec3 pigment=mix(shadow_tone.rgb,lit_tone.rgb,.30+.47*gleam);
	ALBEDO=mix(pigment,vec3(.84,.96,.96),clamp(foam,0.,.86));
	ROUGHNESS=mix(.22,.55,foam); SPECULAR=.53;
	EMISSION=ALBEDO*(.16+foam*.26);
}
