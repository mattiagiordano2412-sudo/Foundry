shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

#include "res://assets/finish_library.gdshaderinc"
#include "res://assets/weather/surface.gdshaderinc"

#include "res://assets/world_art_lanterns.gdshaderinc"

uniform sampler2D finish_detail : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D finish_atlas : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
uniform int surface_language = 0;
uniform vec2 slab_pitch = vec2(1.0, .74);
varying vec3 street_pos;

void vertex() {
	street_pos=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}

float street_hash(vec2 p) {
	return fract(sin(dot(mod(p,137.),vec2(13.71,91.83)))*17459.139);
}

vec3 painted_surface(vec2 uv, int choice) {
	vec2 cell=vec2(float(choice%2),float(choice/2));
	vec2 sample_uv=abs(fract(uv*.5)*2.-1.);
	return textureGrad(finish_atlas, cell*.5+vec2(.02)+sample_uv*.46, dFdx(uv)*.46, dFdy(uv)*.46).rgb;
}

void fragment() {
	vec2 tiles=street_pos.xz/slab_pitch;
	tiles.x+=mod(floor(tiles.y),2.)*.5;
	vec2 coord=fract(tiles);
	vec2 edge=min(coord,1.-coord);
	float e=min(edge.x,edge.y);
	float softness=clamp(fwidth(e)*.75,.002,.095);
	float joint=1.-smoothstep(.013-softness,.024+softness,e);
	float shoulder=smoothstep(.018,.04,e)*(1.-smoothstep(.045,.072,e));
	float random_tone=street_hash(floor(tiles));
	vec2 uv=street_pos.xz*.62;
	vec3 grain=texture(finish_detail,uv).rgb;
	vec4 mineral=foundry_finish(uv*1.14,1);
	float dist=length(CAMERA_POSITION_WORLD-street_pos);
	float close=1.-smoothstep(22.,69.,dist);
	vec3 diffuse=painted_surface(uv*.81,surface_language==1 ? 1 : 0);
	vec3 stone=mix(COLOR.rgb,diffuse,.48)*(.88+.21*random_tone+(.12*(mineral.b-.4))) * mix(vec3(.86),grain,.15);
	if (surface_language==0) {
		// Inlaid courses on the shore promenade, not holes in the pavement.
		float r=abs(street_pos.z-(1176.65+.08*(street_pos.x-1360.)));
		float border=smoothstep(3.37,3.54,r)*(1.-smoothstep(3.91,4.05,r));
		float edge_ceramic=smoothstep(4.28,4.38,r)*(1.-smoothstep(4.61,4.72,r));
		stone=mix(stone,painted_surface(uv*.71,3)*(.84+.21*random_tone),border);
		stone=mix(stone,painted_surface(uv*.71,2)*(.84+.21*random_tone),edge_ceramic*.93);
	}
	float contact=1.-joint*.32+shoulder*.095;
	ALBEDO=stone*contact;
	ROUGHNESS=mix(mineral.a,.9,joint);
	SPECULAR=.26;
	NORMAL=foundry_relief_normal(normalize(NORMAL),VERTEX,uv,(mineral.rg*2.-1.)*close*.45);
	wx_ground(street_pos,1.,.53,abs(dot(normalize(NORMAL),normalize(VIEW))),ALBEDO,ROUGHNESS,SPECULAR);
	EMISSION += foundry_lantern(street_pos) * (.32) * (.55 + .45 * max(ALBEDO.r, max(ALBEDO.g, ALBEDO.b)));
}
