shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

#include "res://assets/finish_library.gdshaderinc"

#include "res://assets/world_art_lanterns.gdshaderinc"
#include "res://assets/world_art_coat.gdshaderinc"

uniform vec4 wall : source_color = vec4(.53,.47,.42,1.);
uniform vec4 glass : source_color = vec4(.16,.33,.46,1.);
uniform vec4 frame_color : source_color = vec4(.3,.25,.19,1.);
uniform sampler2D finish_detail : repeat_enable, filter_linear_mipmap;
uniform float pattern = 0.0;
uniform int opening = 0;
uniform int structure = 0;
uniform bool masonry = false;
uniform bool lite = false;

// Night visibility and the evening/midnight occupancy ratio.

varying vec2 facade;
varying vec2 extent;
varying vec3 world;

void vertex() {
	vec3 axis = UV2.x * MODEL_MATRIX[0].xyz + UV2.y * MODEL_MATRIX[2].xyz;
	extent = vec2(length(axis), length(MODEL_MATRIX[1].xyz));
	facade = UV * extent;
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float hash(vec2 p) {
	return fract(sin(dot(mod(p, 127.0), vec2(19.31,74.62)))*17381.71);
}

float segment(float low, float high, float value, float feather) {
	return smoothstep(low-feather, low+feather, value) * (1.-smoothstep(high-feather, high+feather, value));
}

// Center complete cells on each physical face. Clipped repeats at a corner,
// over a setback or directly under the roof are never emitted.
vec4 facade_grid(vec2 position, vec2 dimensions, vec2 nominal, vec2 reserve, float aa) {
	vec2 free = max(dimensions-reserve*2.,vec2(.01));
	vec2 count = max(floor(free/nominal+.25),vec2(1.));
	vec2 pitch = min(free/count,nominal*1.35);
	vec2 pad = (dimensions-count*pitch)*.5;
	vec2 relative = (position-pad)/max(pitch,vec2(.05));
	vec2 region = segment(pad.x,pad.x+pitch.x*count.x,position.x,aa)*vec2(
		segment(pad.y,pad.y+pitch.y*count.y,position.y,aa),1.);
	float eligible = step(1.46,dimensions.x)*step(1.82,dimensions.y);
	return vec4(fract(relative),region.x*eligible,hash(floor(relative)));
}

void fragment() {
	vec2 nominal = vec2(mix(2.42,3.54,pattern),3.22);
	vec2 reserve = vec2(.28,.29);
	if (opening==1) { nominal=vec2(2.40,3.30); reserve=vec2(.42,.34); }
	if (opening==2) { nominal=vec2(4.44,3.30); reserve=vec2(.52,.38); }
	if (opening==3) { nominal=vec2(2.82,3.16); reserve=vec2(.33,.31); }
	if (opening==4) { nominal=vec2(3.43,3.24); reserve=vec2(.43,.33); }
	if (opening==5) { nominal=vec2(3.07,3.39); reserve=vec2(.37,.32); }
	if (opening==6) { nominal=vec2(3.12,2.88); reserve=vec2(.38,.47); }
	if (opening==7) { nominal=vec2(2.55,3.19); reserve=vec2(.36,.34); }
	if (structure==1) { reserve.x=max(reserve.x,.54); }
	if (structure==2) { reserve.y=max(reserve.y,.46); }

	float d_to_eye=length(CAMERA_POSITION_WORLD-world);
	float close=1.-smoothstep(42.,150.,d_to_eye);
	float aa=clamp(max(length(dFdx(facade)),length(dFdy(facade)))*.48,.008,.09);
	vec4 g=facade_grid(facade,extent,nominal,reserve,aa);
	vec2 c=g.xy;
	float gmask=g.z;
	float scene_cell=hash(floor((world.xz-facade.x)*.063));
	float unique=fract(g.w+scene_cell*.7);
	float l=.18,r=.82,b=.17,t=.83;
	float arch=0.,vertical=0.,horizontal=0.,double_mull=0.,shutters=0.;
	if (opening==0) { l=.22;r=.78;b=.21;t=.85; arch=.23;vertical=1.; }
	if (opening==1) { l=.30;r=.70;b=.17;t=.88;vertical=1.;horizontal=1.; }
	if (opening==2) { l=.085;r=.915;b=.24;t=.73;double_mull=1.; }
	if (opening==3) { l=.265;r=.735;b=.24;t=.78;vertical=1.;horizontal=1.;shutters=1.; }
	if (opening==4) { l=.14;r=.86;b=.29;t=.83;vertical=1.; }
	if (opening==5) { l=.20;r=.80;b=.37;t=.82;arch=.13;vertical=1.;horizontal=1.;double_mull=1.; }
	if (opening==6) { l=.095;r=.905;b=.63;t=.83;double_mull=1.; }
	if (opening==7) { l=.23;r=.77;b=.26;t=.75;vertical=1.;horizontal=1.;shutters=1.; }
	float half_w=max(.05,(r-l)*.5);
	float domed=t-arch*pow(clamp(abs(c.x-.5)/half_w,0.,1.),2.);
	float rect=segment(l,r,c.x,.015)*segment(b,domed,c.y,.019)*gmask;
	float pane=segment(l+.030,r-.030,c.x,.012)*segment(b+.043,domed-.040,c.y,.016);
	float uprights=segment(.480,.520,c.x,.012)*vertical;
	uprights=max(uprights,double_mull*max(segment(.327,.352,c.x,.010),segment(.647,.673,c.x,.010)));
	float sill=segment(l-.034,r+.034,c.x,.017)*segment(b-.055,b-.008,c.y,.014)*gmask;
	float crossbar=segment(mix(b,t,.59)-.014,mix(b,t,.59)+.015,c.y,.010)*horizontal;
	pane*=1.-max(uprights,crossbar)*close;
	float slats=shutters*segment(b,domed,c.y,.02)*gmask*max(segment(l-.14,l-.031,c.x,.012),segment(r+.031,r+.14,c.x,.012))
		*(.72+.28*smoothstep(.22,.62,fract(c.y*24.)));
	float band=segment(.035,.081,c.y,.013)*gmask;
	vec2 grain=texture(finish_detail,facade*.64).rg;
	vec2 coat_uv=facade*(masonry ? .46:.60);
	vec4 finish_coat=foundry_finish(coat_uv,masonry ? 1:0);
	float detail_fade=1.-smoothstep(24.,85.,d_to_eye);
	float plinth = 1.-smoothstep(.2,.82,facade.y);
	vec3 stone=wall.rgb*(.97+(finish_coat.b-.5)*(.31+.13*detail_fade)+.07*(grain.x-.5)+.07*(unique-.5)-plinth*.12);
	if (detail_fade>.03) {
		vec2 swatch = masonry ? vec2(0.,1.) : vec2(0.,0.);
		vec3 painted = exterior_grain(coat_uv*.75,swatch);
		float mean = dot(painted,vec3(.2126,.7152,.0722));
		stone *= 1.0+(mean-(masonry ? .68 : .81))*detail_fade*.30;
	}
	if (masonry) {
		vec2 brick=facade / (opening==5 ? vec2(.31,.14) : vec2(.48,.235));
		brick.x+=mod(floor(brick.y),2.)*.5;
		vec2 edges=min(fract(brick),1.-fract(brick));
		float mortar=1.-smoothstep(.028,.081,min(edges.x,edges.y));
		stone*=mix(1.,.92+hash(floor(brick))*.20-mortar*.28,close);
	}
	if (opening==1 || opening==4) {
		stone=mix(stone,frame_color.rgb*.87,band*.26);
	}
	vec3 n=normalize(NORMAL);
	float grazing=pow(1.-abs(dot(n,normalize(VIEW))),2.1);
	vec3 sky=glass.rgb*(.67+.40*unique+.28*c.y);
	vec3 reflected = normalize((INV_VIEW_MATRIX * vec4(reflect(-normalize(VIEW),n),0.)).xyz);
	float blue_sky = smoothstep(-.25,.62,reflected.y);
	vec3 upper=glass.rgb*.55+mix(vec3(.059,.19,.26),vec3(.135,.43,.58),blue_sky);
	upper = mix(upper,glass.rgb*.66+vec3(.08,.095,.25),foundry_architecture_night.x*.78);
	float horizon=smoothstep(.24,.69,c.y+.11*sin(world.x*.032+world.z*.037));
	sky=mix(sky,upper,.19+.27*grazing+.23*horizon);
	// A soft sweep across multiple panes; the different crown profiles
	// catch it at different heights rather than identical flat blue.
	float streak = exp(-pow((reflected.y-.16)*4.3,2.0))*(.48+.52*grazing);
	sky += mix(vec3(.11,.24,.31),vec3(.19,.13,.35),foundry_architecture_night.x)*streak*.32;
	if (!lite) {
		float blind=segment(.39,.90,c.y,.023)*step(.70,unique);
		vec3 blind_color=mix(glass.rgb,wall.rgb,.29)*(.71+.17*step(.29,fract(c.y*16.)));
		sky=mix(sky,blind_color,.53*blind*close);
	}
	vec3 trim=mix(frame_color.rgb,stone,.27);
	float aperture_edge = max(0., segment(l-.052,r+.052,c.x,.015)*segment(b-.042,domed+.043,c.y,.017)*gmask-rect);
	float soffit=segment(domed-.067,domed-.009,c.y,.014)*gmask;
	vec3 surface=mix(stone,trim,slats*.82);
	surface*=1.-aperture_edge*close*.43;
	sky*=1.-soffit*.20;
	surface=mix(surface,mix(stone,frame_color.rgb,.37),sill);
	ALBEDO=mix(surface,mix(trim,sky,pane),rect);
	// Lit panes cluster in a few stories and vary by window. The trim
	// stays dark. Use emission, not a local light per window.
	float floor_group=hash(vec2(floor(world.y/6.),mod(floor(world.x/18.)+floor(world.z/17.),67.)));
	float occupied=smoothstep(.35,.68,unique*.67+floor_group*.33-foundry_architecture_night.y*.16);
	float powered=foundry_architecture_night.x*occupied*pane*rect;
	vec3 lit_pane=mix(vec3(.86,.47,.16),vec3(1.,.79,.44),floor_group);
	ALBEDO=mix(ALBEDO,lit_pane,powered*.50);
	// Bright, legible occupied rooms from street and skyline. Colour is on
	// the glazing only, not a scene-wide exposure or a light per building.
	float lived_in_center=1.-smoothstep(.42,1.30,length((world.xz-vec2(-1181.,-334.))/vec2(330.,296.)));
	float lived_in_coast=1.-smoothstep(.38,1.34,length((world.xz-vec2(1284.,1034.))/vec2(499.,420.)));
	float heart=max(lived_in_center,lived_in_coast);
	float low_front=1.-smoothstep(4.5,12.0,facade.y);
	vec3 window_tone=mix(lit_pane,vec3(1.,.72,.35),heart*.36);
	window_tone=mix(window_tone,vec3(.39,.75,.93),smoothstep(.83,.99,floor_group)*heart*.73);
	float read_at_height=mix(1.02,1.95,heart)*(1.+low_front*.36);
	EMISSION=sky*pane*rect*(.045+.085*horizon)+window_tone*powered*read_at_height;
	ROUGHNESS=mix(finish_coat.a,.25+unique*.12,pane*rect);
	NORMAL=foundry_relief_normal(n,VERTEX,coat_uv,(finish_coat.rg*2.-1.)*detail_fade*(1.-rect)*.48);
	SPECULAR=mix(.26,.58,pane*rect);
	EMISSION += foundry_lantern(world) * (.34) * (.55 + .45 * max(ALBEDO.r, max(ALBEDO.g, ALBEDO.b)));
}
