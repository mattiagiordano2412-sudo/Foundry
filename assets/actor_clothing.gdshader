shader_type spatial;
render_mode diffuse_burley;

#include "res://assets/npc_round_eyes.gdshaderinc"

uniform sampler2D finish_detail : repeat_enable, filter_linear_mipmap;
uniform vec4 jacket : source_color;
uniform vec4 trousers : source_color;
uniform vec4 trim : source_color;
uniform vec4 skin : source_color;
uniform int uniform_style = 0;
uniform bool round_npc_eyes = false;

varying vec3 rest_position;

void vertex() {
	rest_position = vec3(UV, UV2.x);
}

float area(float a, float b, float v, float blend) {
	return smoothstep(a-blend,a+blend,v) * (1.0-smoothstep(b-blend,b+blend,v));
}

void fragment() {
	vec3 p = rest_position;
	float x = abs(p.x);
	float front = smoothstep(.055,.105,p.z);
	float back = smoothstep(.065,.105,-p.z);
	float collar = smoothstep(1.167,1.230,p.y);
	float sleeve = smoothstep(.25,.33,x) * smoothstep(.655,.76,p.y);
	float hands = smoothstep(.355,.394,x) * (1.0-smoothstep(.70,.75,p.y));
	float top = max(smoothstep(.681,.718,p.y),sleeve);
	float hem = area(.699,.732,p.y,.008)*(1.0-sleeve);
	float grip = area(.723,.761,p.y,.009)*smoothstep(.325,.38,x);
	float ankle = 1.0-smoothstep(.167,.207,p.y);
	float sole = 1.0-smoothstep(.034,.060,p.y);
	float close = 1.0-smoothstep(5.0,13.0,-VERTEX.z);

	vec2 texel = (p.xy + p.z * vec2(.37,.14))*1.40;
	vec4 textile = texture(finish_detail,texel);
	vec3 canvas = mix(trousers.rgb,jacket.rgb,top);
	canvas *= 1.0 + (textile.r-.49)*.58*close;
	canvas *= 1.0 - .29*max(grip,hem*.67);
	float rib = max(hem,grip)*(.5+.5*cos(p.x*361.0+p.z*212.0));
	canvas *= 1.0 + rib*.15*close;

	if (uniform_style == 0) {
		float placket = (1.0-smoothstep(.019,.032,x))*area(.734,1.168,p.y,.008)*front;
		float teeth = (1.0-smoothstep(.005,.010,x))*smoothstep(.12,.45,fract(p.y*70.0))*placket;
		float lining = (1.0-smoothstep(.027,.071,x+max(0.0,1.20-p.y)*.45)) * front * smoothstep(1.052,1.196,p.y);
		float yoke = area(1.011,1.051,p.y+.13*x,.009)*back;
		float pocket = area(.087,.174,x,.01)*area(.826,.864,p.y+x*.42,.009)*front;
		float shoulder = area(1.057,1.086,p.y,.009)*area(.139,.362,x,.032);
		canvas = mix(canvas,jacket.rgb*.43,placket*.8+pocket*.77);
		canvas = mix(canvas,trim.rgb,.68*teeth+.44*yoke+.47*shoulder);
		canvas = mix(canvas,skin.rgb*.80,lining);
	} else {
		float chest = area(.78,1.07,p.y,.026)*(1.0-smoothstep(.15,.26,x))*front;
		float shoulder = area(1.01,1.14,p.y,.026)*smoothstep(.114,.27,x);
		float knee = area(.314,.479,p.y,.019)*smoothstep(.027,.10,p.z);
		float seams = area(.744,.758,p.y,.004)*(front+back)*close;
		canvas = mix(canvas,trim.rgb,max(chest*.45,max(knee*.54,shoulder*.56)));
		canvas = mix(canvas,trim.rgb*.52,seams*.58);
	}
	float boot_cap = smoothstep(.063,.10,p.z)*ankle;
	vec3 shoe = mix(trousers.rgb*.67,trim.rgb*.47,boot_cap*.77) * (.78+textile.g*.32);
	shoe = mix(shoe,trousers.rgb*.41,sole*.89);
	canvas = mix(canvas,shoe,ankle);
	float bare = max(collar,hands);
	ALBEDO = mix(canvas,skin.rgb*(.96 + textile.g*.063),bare);
	ROUGHNESS = mix(.85 + textile.r*.10,.62,bare);
	SPECULAR = mix(.25,.43,bare);
	if (round_npc_eyes) {
		vec2 eyes = npc_eye_coverage(p, 1.0);
		ALBEDO = npc_eye_albedo(ALBEDO, eyes);
		EMISSION = vec3(.10, .11, .13) * eyes.y;
	}
}
