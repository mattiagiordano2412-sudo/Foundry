shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

// UV.x runs once along each elevation. UV2 carries the direction of that
// elevation so the window spacing stays in metres after instance scaling.
uniform vec4 wall : source_color = vec4(.53,.47,.42,1.);
uniform vec4 glass : source_color = vec4(.16,.33,.46,1.);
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
	return fract(sin(dot(p,vec2(19.31,74.62)))*17381.71);
}

void fragment() {
	float pace = mix(2.45,3.55,pattern);
	vec2 panel = facade / vec2(pace,3.28);
	vec2 cell = fract(panel);
	float frame = smoothstep(.032,.050,min(cell.x,1.0-cell.x));
	float cut = (1.0-glazing)*.52;
	float window = smoothstep(cut,cut+.014,cell.x)*(1.0-smoothstep(1.0-cut-.014,1.0-cut,cell.x));
	window *= smoothstep(.19,.21,cell.y)*(1.0-smoothstep(.83,.88,cell.y));
	float course = smoothstep(.019,.032,min(cell.y,1.0-cell.y));
	float sill = smoothstep(.17,.185,cell.y)*(1.0-smoothstep(.204,.221,cell.y));
	float tint = .5;
	if (!lite) {
		tint = hash(floor(panel)+floor(world.xz*.19));
	}
	if (curtain) {
		window = frame * course;
	}

	vec3 stone = wall.rgb*(.82 + .16*course + .06*frame + .04*tint);
	if (masonry && !lite) {
		vec2 brick = facade / vec2(.43, .215);
		brick.x += mod(floor(brick.y), 2.0) * .5;
		vec2 field = abs(fract(brick) - .5);
		float brick_mask = 1.0 - smoothstep(.44, .475, max(field.x, field.y));
		float brick_range = 1.0 - smoothstep(13.0, 60.0, distance(CAMERA_POSITION_WORLD, world));
		float grain = .89 + hash(floor(brick)) * .23;
		stone *= mix(1.0, mix(.71, grain, brick_mask), brick_range * .58);
	}
	vec3 sky = glass.rgb * (.84 + .28*tint + cell.y*.19);
	float viewed = abs(dot(NORMAL,VIEW));
	sky = mix(sky,vec3(.16,.35,.47),(.20+.17*pattern)*(1.0-viewed));
	if (!lite) {
		float reflection = smoothstep(.55,.95,sin(world.x*.21+world.z*.064))*.085;
		sky += reflection*vec3(.50,.75,.88);
	}
	ALBEDO = mix(stone + sill*.053*wall.rgb,sky,window);
	EMISSION = sky * window * (.21 + .12 * pattern);
	ROUGHNESS = mix(.84,.34,window);
	SPECULAR = lite ? 0.0 : mix(.26,.55,window);
}
