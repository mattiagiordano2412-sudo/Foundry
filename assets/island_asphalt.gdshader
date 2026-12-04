shader_type spatial;
render_mode cull_disabled, diffuse_burley;

uniform vec4 base_color : source_color = vec4(.25,.25,.27,1.);
varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = world.xz;
	float variation = sin(p.x*.31 + sin(p.y*.17)) * sin(p.y*.27 + cos(p.x*.19));
	float patches = smoothstep(.83,.99,sin(p.x*.114) * sin(p.y*.151 + sin(p.x*.29)));
	float lane_wear = sin(p.y*1.05 + sin(p.x*.036)) * sin(p.x*.37);
	ALBEDO = base_color.rgb * (1.0 + .050*variation + .022*lane_wear - .10*patches);
	ROUGHNESS = .90;
}
