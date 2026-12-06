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
	float low_front=1.-smoothstep(4.4,8.0,world_p.y);
	float close_front=low_front*(1.-smoothstep(19.,88.,distance(CAMERA_POSITION_WORLD,world_p)));
	vec2 u=clamp(UV,vec2(0.),vec2(1.));
	// Softer, broad reflected light on all the glazing. Keep each block's
	// own glass tint instead of painting a single opaque blue over a street.
	float bldg=fract(cell*3.71);
	vec3 high_sky=mix(vec3(.29,.50,.61),vec3(.53,.73,.77),sky);
	reflect=mix(reflect,reflect*.69+high_sky*.30,.27+.13*grazing);
	// At a pedestrian camera the lowest panels have shallow silhouettes
	// and frames. Upper floors retain the inexpensive macro read.
	vec2 inset=vec2(min(u.x,1.-u.x),min(u.y,1.-u.y));
	float frame=1.-smoothstep(.016,.039,min(inset.x,inset.y));
	float mull=1.-smoothstep(.008,.025,abs(u.x-.5));
	float header=1.-smoothstep(.009,.027,abs(u.y-.23));
	float kick=1.-smoothstep(.012,.036,abs(u.y-.83));
	float foil=clamp(frame+mull*.72+header*.71+kick*.96,0.,1.);
	float display=(smoothstep(.16,.27,u.y)-smoothstep(.69,.85,u.y))*smoothstep(.11,.18,inset.x);
	float wall_depth=1.-smoothstep(.18,.71,u.y+.12*(u.x-.5));
	vec2 prop_uv=vec2(u.x+.042*(.5-u.y), u.y);
	float poster=1.-smoothstep(.15,.19,abs(prop_uv.x-(.34+.31*bldg)));
	poster*=smoothstep(.34,.38,u.y)*(1.-smoothstep(.63,.67,u.y));
	float shelves=1.-smoothstep(.036,.073,abs(fract(u.y*4.7+bldg*.10)-.75));
	float terrace=display*mix(poster,shelves,.19+.60*bldg);
	vec3 floor_tint=mix(vec3(.19,.32,.32),vec3(.45,.32,.22),bldg);
	vec3 recess=mix(floor_tint*.59,floor_tint,wall_depth)+terrace*vec3(.17,.13,.087);
	vec3 plate=mix(reflect+shine*.13,recess,close_front*(.42+.20*(1.-grazing)));
	vec3 room=mix(warm.rgb,vec3(.36,.74,.96),smoothstep(.82,.99,cell)*.76);
	ALBEDO=mix(plate,warm.rgb*blinds,pane*lit*(.76-close_front*.18));
	ALBEDO=mix(ALBEDO,vec3(.145,.21,.23),foil*close_front*.78);
	EMISSION=room*blinds*pane*lit*(1.23+.62*low_front);
	EMISSION*=1.-foil*close_front*.88;
	EMISSION+=room*display*close_front*(.013+.18*lit)*(.67+.33*terrace);
	ROUGHNESS=.25+.18*lit+.08*close_front;SPECULAR=.61;
}
