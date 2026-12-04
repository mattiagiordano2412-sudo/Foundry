shader_type canvas_item;

uniform sampler2D scene_color : hint_screen_texture, filter_linear_mipmap;
uniform float opening : hint_range(0.0, 1.0) = 0.0;
uniform float blur : hint_range(0.0, 3.0) = 2.8;

void fragment() {
	vec2 p = SCREEN_UV - vec2(.5,.5);
	float rim = abs(p.y + .025 * sin(p.x*7.)) + p.x*p.x*.14;
	float lid = smoothstep(opening*.68-.16,opening*.68-.095,rim);
	vec3 scene = textureLod(scene_color,SCREEN_UV,blur).rgb;
	COLOR = vec4(mix(scene,vec3(.010,.013,.018),lid),1.);
}
