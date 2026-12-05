shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, blend_mix, fog_disabled;

uniform float density = 0.0;
uniform float time_of_weather = 0.0;
uniform bool snow = false;
uniform vec2 wind = vec2(0.0);
uniform vec4 precip_color : source_color = vec4(.66,.80,.91,1.);
varying float soft;

void vertex() {
	vec3 seed = INSTANCE_CUSTOM.xyz;
	float jump_rate = snow ? .12 : .73;
	float tau = time_of_weather;
	vec2 drift = wind*tau*(snow ? .017 : .037);
	vec3 block = fract(seed + vec3(drift.x,-tau*jump_rate*(.79+seed.z*.38),drift.y));
	vec2 xz = (block.xz-.5)*vec2(31.,31.);
	float r = length(xz);
	soft = clamp((1.-smoothstep(8.,15.2,r))*smoothstep(.0,.13,block.y)
		*(1.-smoothstep(.78,.99,block.y)),0.,1.);
	float fall = snow ? .16+.063*seed.x : .63+seed.x*.64;
	if (snow) {
		xz += vec2(sin(tau*2.7+seed.x*24.),cos(tau*1.9+seed.z*32.))*.33;
	} else {
		VERTEX.xz -= VERTEX.y*wind*.19;
	}
	VERTEX *= fall;
	VERTEX += vec3(xz.x,block.y*17.-6.,xz.y);
}

void fragment() {
	float horizontal = 1.-smoothstep(.18,.48,abs(UV.x-.5));
	float vertical = snow ? (1.-smoothstep(.13,.5,abs(UV.y-.5))) : smoothstep(0.,.28,UV.y)*(1.-smoothstep(.76,1.,UV.y));
	ALBEDO = precip_color.rgb;
	ALPHA = soft*horizontal*vertical*density*(snow ? .82 : .56);
}
