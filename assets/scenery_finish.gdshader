shader_type spatial;
render_mode diffuse_burley;

uniform sampler2D finish_detail : repeat_enable, filter_linear_mipmap;
uniform vec4 base_color : source_color = vec4(1.0);
uniform int finish = 0;
uniform bool instanced_finish = false;

varying vec3 world;
varying vec3 axes;
varying flat int surface_type;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	axes = MODEL_NORMAL_MATRIX * NORMAL;
	surface_type = instanced_finish ? int(round(INSTANCE_CUSTOM.x * 5.0)) : finish;
}

void fragment() {
	vec3 axis = abs(normalize(axes));
	vec2 coordinates = axis.y > 0.62 ? world.xz : (axis.x > axis.z ? world.zy : world.xy);
	vec2 density = surface_type == 2 ? vec2(0.55, 1.8) : vec2(surface_type == 1 ? 0.46 : 0.76);
	vec4 detail = texture(finish_detail, coordinates * density);
	float relief = surface_type == 1 ? detail.r : (surface_type == 2 ? detail.b : (surface_type == 3 ? detail.a : detail.g));
	float strength = surface_type == 2 ? 0.48 : (surface_type == 1 ? 0.60 : (surface_type == 3 ? 0.39 : 0.27));
	vec3 pigment = COLOR.rgb;
	if (!OUTPUT_IS_SRGB) {
		pigment = mix(pigment / 12.92, pow((pigment + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), pigment));
	}
	float shading = mix(0.88, 1.04, smoothstep(-0.15, 0.72, normalize(axes).y));
	ALBEDO = base_color.rgb * pigment * shading * (1.0 + (relief - 0.51) * strength);
	ROUGHNESS = surface_type == 4 ? mix(0.53, 0.78, relief) : mix(0.74, 0.99, detail.r);
	SPECULAR = surface_type == 4 ? 0.43 : 0.24;
	if (surface_type == 5) {
		float reflection = pow(1.0-abs(dot(normalize(NORMAL),normalize(VIEW))),2.0);
		vec3 reflected_sky = ALBEDO*.43 + vec3(.08,.18,.27);
		ALBEDO = mix(ALBEDO,reflected_sky,.15 + reflection*.55);
		EMISSION = ALBEDO*.09;
		ROUGHNESS = .25;
		SPECULAR = .56;
	}
}
