shader_type spatial;
render_mode unshaded;
global uniform vec2 foundry_architecture_night;
void fragment() {
	float on=smoothstep(.15,.83,foundry_architecture_night.x);
	ALBEDO=mix(vec3(.33,.25,.18),vec3(1.,.73,.42),on);
	EMISSION=vec3(1.,.64,.24)*on*.91;
}
