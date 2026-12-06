shader_type spatial;
render_mode cull_back, specular_schlick_ggx;
global uniform vec2 foundry_architecture_night;
void fragment() {
	float power=smoothstep(.08,.70,foundry_architecture_night.x);
	ALBEDO=vec3(.93,.65,.29);
	EMISSION=vec3(1.,.51,.18)*power*2.1;
	ROUGHNESS=.42;
}
