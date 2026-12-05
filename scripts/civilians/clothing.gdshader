shader_type spatial;
render_mode diffuse_burley;

#include "res://assets/npc_round_eyes.gdshaderinc"

uniform sampler2D finish_detail : repeat_enable, filter_linear_mipmap;
uniform vec4 jacket : source_color;
uniform vec4 trousers : source_color;
uniform vec4 trim : source_color;
uniform vec4 skin : source_color;
uniform int outfit = 0;
uniform int cut = 0;
uniform float head_width = 1.0;

varying vec3 rest_position;

void vertex() {
	rest_position = vec3(UV, UV2.x);
}

float band(float lower, float upper, float at, float edge) {
	return smoothstep(lower-edge,lower+edge,at)*(1.0-smoothstep(upper-edge,upper+edge,at));
}

void fragment() {
	vec3 p = rest_position;
	float x = abs(p.x);
	float front = smoothstep(.034,.12,p.z);
	float arm = smoothstep(.228,.345,x);
	float collar = smoothstep(1.145,1.216,p.y-abs(p.x)*.13);
	float boot_height = outfit == 6 || outfit == 7 ? .188 : .117;
	float ankle = 1.0-smoothstep(boot_height-.009,boot_height+.011,p.y);
	float sole = 1.0-smoothstep(.034,.059,p.y);
	float cuff = .729;
	if (outfit == 3 || outfit == 8) {
		cuff = .958;
	} else if (outfit == 1 || outfit == 4) {
		cuff = .785+float(cut)*.013;
	}
	float hand = arm*(1.0-smoothstep(cuff-.012,cuff+.013,p.y));
	float hem = outfit == 0 ? .666 : .69;
	if (outfit == 4 || outfit == 9) {
		hem = .624-.022*float(cut);
	}
	float top = max(smoothstep(hem-.016,hem+.018,p.y),arm*smoothstep(.52,.56,p.y));
	float mask = (1.0-arm)*front;
	float seam = band(hem,hem+.024,p.y,.006)*(1.0-arm);
	float short_legs = outfit == 8 || (outfit == 3 && cut != 1) ? band(.142,.352+float(cut)*.021,p.y,.011) : 0.0;
	float bare = max(max(collar,hand),short_legs);
	vec4 finish = texture(finish_detail,(p.xy+p.z*vec2(.38,.17))*1.4);
	float close = 1.0-smoothstep(5.5,15.0,-VERTEX.z);
	vec3 canvas = mix(trousers.rgb,jacket.rgb,top);
	canvas *= 1.0+(finish.r-.49)*.53*close;
	canvas *= 1.0-seam*.29;

	if (outfit == 0 || outfit == 4 || outfit == 5 || outfit == 9) {
		float closure = band(hem+.024,1.16,p.y,.009)*(1.0-smoothstep(.008,.025,x))*front;
		float collar_line = band(1.065,1.20,p.y+.28*x,.012)*band(.025,.109,x,.012)*front;
		float pocket = band(.098,.176,x,.009)*band(.80,.827,p.y+x*.29,.007)*front;
		canvas = mix(canvas,trim.rgb,collar_line*.80);
		canvas = mix(canvas,jacket.rgb*.39,max(closure*.76,pocket*.75));
		if (outfit == 9) {
			float scarf = band(1.101,1.18,p.y,.009)*band(.0,.121,x,.02);
			scarf = max(scarf,band(.92,1.128,p.y,.01)*band(.035,.087,p.x,.01)*front);
			canvas = mix(canvas,trim.rgb,scarf);
		}
	} else if (outfit == 1 || outfit == 7) {
		float bib = band(.69,1.02,p.y,.018)*(1.0-smoothstep(.102,.15,x))*mask;
		float straps = band(.97,1.19,p.y,.012)*band(.083,.121,x,.01)*front;
		float pocket = band(.789,.88,p.y,.01)*band(.027,.105,x,.006)*front;
		canvas = mix(canvas,trousers.rgb*.85,max(bib,straps));
		canvas = mix(canvas,trim.rgb*.63,pocket*.65);
	} else if (outfit == 6) {
		float vest = band(.712,1.178,p.y,.017)*(1.0-smoothstep(.164,.236,x));
		float stripe = max(band(.813,.852,p.y,.005),band(.907,.94,p.y,.005));
		canvas = mix(canvas,trim.rgb,vest*.92);
		canvas = mix(canvas,vec3(.76,.72,.58),vest*stripe*.85);
		canvas = mix(canvas,jacket.rgb*.35,band(.010,.027,x,.008)*vest*.84*front);
	} else {
		float rib = band(.796,1.052,p.y,.015)*band(.12,.188,x,.016);
		float pattern = band(.83,.944,p.y,.008)*front;
		if (outfit == 8) {
			pattern = smoothstep(.38,.60,sin(p.y*62.0))*top;
		}
		canvas = mix(canvas,trim.rgb,max(rib,pattern)*.71);
	}
	vec3 footwear = mix(trousers.rgb*.56,trim.rgb*.43,smoothstep(.045,.109,p.z));
	footwear = mix(footwear,vec3(.068,.063,.071),sole*.88);
	canvas = mix(canvas,footwear,ankle);
	vec2 eyes = npc_eye_coverage(p, head_width);
	ALBEDO = npc_eye_albedo(mix(canvas,skin.rgb*(.96+finish.g*.095),bare), eyes);
	EMISSION = vec3(.10, .11, .13) * eyes.y;
	ROUGHNESS = mix(.84+finish.r*.09,.62,bare);
	SPECULAR = mix(.24,.39,bare);
}
