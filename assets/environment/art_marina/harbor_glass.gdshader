shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;
global uniform vec2 foundry_architecture_night;
uniform vec4 glass : source_color=vec4(.17,.43,.55,1.);
uniform vec4 warm : source_color=vec4(.98,.68,.39,1.);
varying vec3 world_p;
void vertex(){world_p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;}
void fragment(){
	float y_clamped=clamp(1.-UV.y,0.,1.);
	float grazing=pow(1.-abs(dot(NORMAL,VIEW)),3.);
	float sky=smoothstep(.03,.93,y_clamped);
	float s=UV.x+.62*UV.y;
	float shine=smoothstep(.71,.74,s)*(1.-smoothstep(.76,.80,s))*.27;
	float blinds=.93+.07*smoothstep(.16,.27,abs(fract(UV.y*10.)-.5));
	vec3 reflect=mix(glass.rgb*.48,glass.rgb*.92+vec3(.102,.25,.29),sky*.61+.37*grazing);
	float cell=fract(sin(dot(mod(floor(world_p.xz*.19),113.),vec2(17.91,31.41)))*4839.541);
	float storey_spin=fract(sin(floor(world_p.y*.37)*51.17+cell*24.03)*4281.31);
	float group=mix(cell,storey_spin,.38);
	float lit=foundry_architecture_night.x*smoothstep(.16,.62,group-foundry_architecture_night.y*.16);
	float pane=smoothstep(.0,.13,y_clamped)*(1.-smoothstep(.92,1.,y_clamped));
	ALBEDO=mix(reflect+shine*.13,warm.rgb*blinds,pane*lit*.76);
	vec3 room=mix(warm.rgb,vec3(.36,.74,.96),smoothstep(.82,.99,cell)*.76);
	float low_front=1.-smoothstep(4.3,17.,world_p.y);
	EMISSION=room*blinds*pane*lit*(1.23+.62*low_front);
	ROUGHNESS=.25+.18*lit;SPECULAR=.61;
}
