shader_type spatial;
render_mode cull_disabled, diffuse_burley;

#include "res://assets/weather/surface.gdshaderinc"
#include "res://assets/finish_library.gdshaderinc"

#include "res://assets/world_art_lanterns.gdshaderinc"
#include "res://assets/world_art_coat.gdshaderinc"

uniform vec4 base_color : source_color;
uniform sampler2D finish_detail : repeat_enable, filter_linear_mipmap;
uniform bool trail = false;
uniform bool apron = false;
varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float noise_hash(vec2 p) {
	return fract(sin(dot(mod(p, 127.0), vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	vec2 p = world.xz;
	vec4 grain = texture(finish_detail,p*.63);
	float coast = float(p.x>620. && p.y>520.) + float(p.y< -850. && p.x<475.);
	float port = float(p.x< -1390. && p.y< -600.);
	float civic = float(p.x< -1058. && p.y<110.);
	float old = (1.-civic)*float(p.x< -560. && p.y<275.);
	float flow = .52+sin(p.x*.101+p.y*.037)*sin(p.y*.091-p.x*.06)*.23;
	vec3 tint = mix(vec3(1.),vec3(.99,1.055,1.065),coast*.42);
	tint = mix(tint,vec3(1.02,.985,.91),port*.38+old*.23);
	vec2 mineral_uv=p*.55;
	vec4 mineral=foundry_finish(mineral_uv,1);
	float relief_fade=1.-smoothstep(18.,52.,length(CAMERA_POSITION_WORLD-world));
	float stone = trail ? mix(.84,1.095,grain.r) : .98+(mineral.b-.5)*.40;
	float relief = 1.;
	if (trail) {
		relief = mix(.81,1.15,grain.a*.57+grain.b*.43);
		tint *= mix(vec3(.92,.97,.85),vec3(1.12,1.02,.91),flow);
	} else {
		vec2 uv = apron ? p : UV;
		vec2 scale = mix(vec2(.73,1.24),vec2(.54,.91),min(1.,civic*.35+coast*.75));
		scale = mix(scale,vec2(1.36,2.1),port*.75);
		vec2 t = uv/scale;
		t.x += mod(floor(t.y),2.0)*(.36+.14*coast);
		vec2 edge = min(fract(t),1.-fract(t));
		float edge_dist = min(edge.x,edge.y);
		float soft = min(fwidth(edge_dist)*1.3,.16);
		float joint = smoothstep(.003,.022+soft,edge_dist);
		float bevel = smoothstep(.021,.036,edge_dist)*(1.-smoothstep(.043,.075,edge_dist));
		float tile = noise_hash(floor(t));
		float near_detail = 1.-smoothstep(.05,.21,soft);
		relief = 1.-(1.-joint)*(.25+.11*port)*near_detail+bevel*.085*near_detail;
		relief *= .92+tile*.16;
	}
	ALBEDO = base_color.rgb*tint*stone*relief*(.94+.14*flow);
	if (relief_fade * (trail ? 0. : 1.) > .02) {
		vec3 stone_skin = exterior_grain(p*.48,vec2(1.,0.));
		ALBEDO *= 1. + (dot(stone_skin,vec3(.2126,.7152,.0722))-.77)*(relief_fade * (trail ? 0. : 1.))*.31;
	}
	ROUGHNESS = trail ? mix(.72,.97,grain.g) : mineral.a;
	if (!trail) {
		NORMAL=foundry_relief_normal(normalize(NORMAL),VERTEX,mineral_uv,(mineral.rg*2.-1.)*relief_fade*.57);
	}
	SPECULAR = .21;
	wx_ground(world,1.,.68,abs(dot(normalize(NORMAL),normalize(VIEW))),ALBEDO,ROUGHNESS,SPECULAR);
	EMISSION += foundry_lantern(world) * (trail ? .14 : .52) * (.55 + .45 * max(ALBEDO.r, max(ALBEDO.g, ALBEDO.b)));
}
