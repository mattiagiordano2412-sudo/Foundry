shader_type spatial;

uniform vec4 base_color : source_color;
uniform sampler2D finish_detail : repeat_enable, filter_linear_mipmap;
uniform bool brick = false;
varying vec2 face;

float hash(vec2 p) {
	return fract(sin(dot(mod(p, 127.0), vec2(127.1, 311.7))) * 43758.5453);
}

void vertex() {
	face = VERTEX.xy;
}

void fragment() {
	vec4 grain = texture(finish_detail, face * 0.81);
	float edge_light;
	float tone;
	if (brick) {
		vec2 course = face / vec2(.413,.208);
		course.x += mod(floor(course.y),2.0)*.5;
		vec2 brick_edge = min(fract(course),1.0-fract(course));
		edge_light = smoothstep(.028,.075,min(brick_edge.x,brick_edge.y));
		tone = hash(floor(course));
	} else {
		float rib = face.x/.235;
		edge_light = smoothstep(.035,.18,min(fract(rib),1.0-fract(rib)));
		tone = hash(vec2(floor(rib),0.0));
	}
	float staining = smoothstep(.58,.79,grain.g) * (1.0-smoothstep(.05,.44,UV.y));
	float elevation = brick ? mix(.68,1.08+tone*.20,edge_light) : .81+edge_light*.24+tone*.11;
	ALBEDO = base_color.rgb * elevation * (.89 + grain.r*.25 - staining*.18);
	ROUGHNESS = brick ? mix(.84,.97,grain.r) : mix(.50,.80,grain.g);
	SPECULAR = brick ? .23 : .45;
}
