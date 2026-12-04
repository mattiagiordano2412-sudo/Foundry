shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

// The mesh stores elevation UVs and the face axis separately, so the
// storefront and upper-floor textures keep their scale on rotated buildings.
uniform vec4 wall : source_color = vec4(.53,.47,.42,1.);
uniform vec4 glass : source_color = vec4(.16,.33,.46,1.);
uniform sampler2D finish_detail : repeat_enable, filter_linear_mipmap;
uniform float pattern = 0.0;
uniform float glazing = .50;
uniform bool curtain = false;
uniform bool masonry = false;
uniform bool lite = false;

varying vec2 facade;
varying vec3 world;

void vertex() {
	vec3 axis = UV2.x * MODEL_MATRIX[0].xyz + UV2.y * MODEL_MATRIX[2].xyz;
	facade = vec2(UV.x * length(axis), UV.y * length(MODEL_MATRIX[1].xyz));
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float hash(vec2 p) {
	return fract(sin(dot(mod(p, 127.0), vec2(19.31,74.62)))*17381.71);
}

float segment(float low, float high, float value, float feather) {
	return smoothstep(low-feather, low+feather, value) * (1.0-smoothstep(high-feather, high+feather, value));
}

void fragment() {
	vec2 panels = facade / vec2(mix(2.40,3.55,pattern),3.28);
	vec2 cell = fract(panels);
	float distance_to_view = length(CAMERA_POSITION_WORLD - world);
	float close = 1.0-smoothstep(42.0,150.0,distance_to_view);
	float antialias = clamp(max(fwidth(panels.x),fwidth(panels.y)) * .72, .006, .075);
	vec2 grain = texture(finish_detail, facade * .64).rg;
	float unique = hash(floor(panels) + floor((world.xz - facade.x) * .060));
	float course = segment(.018,.977,cell.y,antialias);
	float reveal_x = curtain ? .058 : (1.0-glazing)*.47;
	float window = segment(reveal_x,1.0-reveal_x,cell.x,antialias);
	window *= segment(curtain ? .055 : .18, curtain ? .929 : .837,cell.y,antialias);
	float recess = segment(reveal_x+.027,1.0-reveal_x-.027,cell.x,antialias);
	recess *= segment(curtain ? .092 : .225,curtain ? .891 : .790,cell.y,antialias);
	float sill = segment(curtain ? .025 : .144,curtain ? .060 : .198,cell.y,antialias);
	sill *= segment(max(.01,reveal_x-.025),1.0-max(.01,reveal_x-.025),cell.x,antialias);
	float mullion = segment(.482,.518,cell.x,antialias) * step(.23,pattern);
	float transom = segment(.657,.682,cell.y,antialias) * step(.45,pattern);
	float frame = recess * (1.0-max(mullion,transom)*close);

	vec3 stone = wall.rgb*(.86 + .15*course + .16*(grain.x-.5) + .11*(unique-.5));
	if (masonry && close>.015) {
		vec2 brick = facade / vec2(.418,.216);
		brick.x += mod(floor(brick.y),2.0)*.5;
		vec2 edges = min(fract(brick),1.0-fract(brick));
		float mortar = 1.0-smoothstep(.018,.075,min(edges.x,edges.y));
		float kiln = hash(floor(brick));
		stone *= mix(1.0,1.03 + kiln*.18 - mortar*.28,close);
	}

	vec3 normal = normalize(NORMAL);
	float grazing = pow(1.0-abs(dot(normal,normalize(VIEW))),2.1);
	vec3 sky = glass.rgb * (.53 + .34*unique + .35*cell.y);
	vec3 reflected_sky = glass.rgb*.43+vec3(.11,.25,.36);
	float horizon = smoothstep(.25,.68,cell.y+.14*sin(world.x*.078+world.z*.062));
	sky = mix(sky,reflected_sky,.17+.30*grazing+.19*horizon);
	if (!lite) {
		float blind = segment(.31,.91,cell.y,antialias)*step(.70,unique);
		float fabric = smoothstep(.18,.48,fract(cell.y*13.0));
		vec3 blind_color = mix(glass.rgb,wall.rgb,.24)*(.71+fabric*.18);
		sky = mix(sky,blind_color,.53*blind*close);
		float lower_reflection = segment(.17,.37,cell.y,antialias)*step(.83,unique);
		sky *= 1.0-lower_reflection*.23*close;
	}
	vec3 trim = mix(stone*.52,glass.rgb*.39,curtain ? .45 : .24);
	ALBEDO = mix(stone+wall.rgb*sill*.16, mix(trim,sky,frame),window);
	EMISSION = sky * frame * window * (.06 + .10 * horizon);
	ROUGHNESS = mix(.84,.24+unique*.10,frame*window);
	SPECULAR = mix(.29,.64,frame*window);
}
