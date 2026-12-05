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
	if (outfit == 11 || outfit == 12) {
		cuff = outfit == 11 ? .965 : .849;
	}
	float hand = arm*(1.0-smoothstep(cuff-.012,cuff+.013,p.y));
	float hem = outfit == 0 ? .666 : .69;
	if (outfit == 4 || outfit == 9) {
		hem = .624-.022*float(cut);
	}
	if (outfit == 10 || outfit == 14) {
		hem = .602 - .012 * float(cut);
	} else if (outfit >= 15) {
		hem = .70 - .017 * float(cut);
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

	if (outfit >= 10 && outfit <= 14) {
		vec3 ivory = vec3(.79,.73,.60);
		float lapel = band(1.005,1.158,p.y + x*.42,.009) * band(.042,.128,x,.012)*mask;
		float opening = band(.922,1.162,p.y,.009) * (1.0-smoothstep(.011,.026+(p.y-.92)*.26,x))*mask;
		float closure = band(hem+.055,1.04,p.y,.008)*band(0.0,.008,x,.004)*mask;
		float row = 1.0-smoothstep(.045,.15,abs(fract(p.y*20.0)-.5));
		float buttons = row*band(.792,1.035,p.y,.01)*band(.025,.038,x,.004)*mask;
		if (outfit == 11 || outfit == 12) {
			float knit = band(.73,1.05,p.y,.02)*smoothstep(.41,.70,sin(p.x*155.0))*close;
			float placket = band(.994,1.154,p.y,.008)*band(0.0,.029,x,.008)*mask;
			canvas = mix(canvas,trim.rgb,max(lapel*.85,placket*.72));
			canvas *= 1.0 - knit * (outfit == 11 ? .15 : .045);
			if (outfit == 12) {
				float deck_line = band(.101,.122,p.y,.006);
				canvas = mix(canvas,ivory,deck_line*.86);
			}
		} else {
			canvas = mix(canvas,ivory,opening*.91);
			canvas = mix(canvas,jacket.rgb*.62,lapel*.92);
			canvas = mix(canvas,trim.rgb,max(buttons,.65*closure));
			if (outfit == 10) {
				float tie = band(.875,1.145,p.y,.01)*band(0.0,.016+smoothstep(.98,1.135,p.y)*.002,x,.009)*mask;
				canvas = mix(canvas,trim.rgb,tie);
			} else if (outfit == 13) {
				float welt = band(.833,.854,p.y,.005)*band(.089,.174,x,.009)*mask;
				canvas = mix(canvas,trim.rgb,welt*.88);
			} else {
				float waist = band(.731,.772,p.y,.007)*(1.0-arm);
				float buckle = band(.741,.762,p.y,.002)*band(.009,.043,x,.004)*mask;
				canvas = mix(canvas,jacket.rgb*.52,waist);
				canvas = mix(canvas,trim.rgb,buckle);
			}
		}
	} else if (outfit >= 15) {
		float zip = band(hem+.022,1.129,p.y,.012)*band(0.0,.009,x,.006)*mask;
		float welt = band(.758,.799,p.y+x*.13,.007)*band(.089,.189,x,.009)*mask;
		float rib_hem = band(hem,hem+.039,p.y,.01)*(1.0-arm);
		canvas = mix(canvas,jacket.rgb*.60,max(zip,rib_hem*.67));
		canvas = mix(canvas,trim.rgb,welt*.70);
		if (outfit == 15) {
			float sleeve = smoothstep(.188,.293,x)*smoothstep(.73,.85,p.y);
			float cuff_stripe = band(.758,.781,p.y,.008)*arm;
			canvas = mix(canvas,trim.rgb,sleeve*.75+(.25*cuff_stripe));
		} else if (outfit == 16) {
			float yoke = band(1.015,1.036,p.y + .08*x,.007)*(1.0-arm);
			float flap = band(.945,.965,p.y,.006)*band(.074,.16,x,.008)*mask;
			canvas = mix(canvas,trim.rgb,max(yoke*.61,flap*.90));
			canvas *= .95 + .10*finish.g;
		} else if (outfit == 17) {
			float cord = band(.907,1.129,p.y,.009)*band(.043,.056,x+.024*(1.12-p.y),.004)*mask;
			float pouch = band(.741,.823,p.y+x*.19,.01)*band(.005,.135,x,.013)*mask;
			canvas = mix(canvas,jacket.rgb*.82,pouch*.91);
			canvas = mix(canvas,trim.rgb,cord*.91);
		} else if (outfit == 18) {
			float yoke = band(.998,1.063,p.y+.36*x,.01)*front;
			float leg_side = band(.214,.257,x,.008)*band(.171,.645,p.y,.01);
			canvas = mix(canvas,trim.rgb,max(yoke,leg_side*.82));
		} else {
			float cargo = band(.347,.497,p.y,.016)*band(.127,.273,x,.016);
			float cargo_edge = band(.469,.505,p.y,.008)*band(.123,.267,x,.016);
			float badge = band(.935,.982,p.y,.007)*band(.105,.171,p.x,.008)*mask;
			canvas = mix(canvas,trousers.rgb*.73,cargo*.86);
			canvas = mix(canvas,trim.rgb,max(cargo_edge*.69,badge*.78));
		}
	} else if (outfit == 0 || outfit == 4 || outfit == 5 || outfit == 9) {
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

