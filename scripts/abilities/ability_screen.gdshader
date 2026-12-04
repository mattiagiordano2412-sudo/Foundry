shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, depth_test_disabled, depth_draw_never;

uniform sampler2D scene_color : hint_screen_texture, repeat_disable, filter_nearest;
uniform sampler2D scene_depth : hint_depth_texture, repeat_disable, filter_nearest;
uniform sampler2D actor_mask : repeat_disable, filter_nearest;
uniform vec2 mask_pixel;
uniform float rage = 0.0;
uniform float focus = 0.0;
uniform float pulse = 0.0;

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

float threat_at(vec2 uv) {
	vec4 actor = texture(actor_mask, uv);
	return actor.a > 0.5 ? actor.b : 0.0;
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec3 color = texture(scene_color, uv).rgb;
	if (focus > 0.0) {
		vec4 actor = texture(actor_mask, uv);
		float actor_depth = dot(round(actor.rg * 255.0), vec2(256.0, 1.0)) * 0.001;
		float depth = texture(scene_depth, uv).r;
		vec4 view = INV_PROJECTION_MATRIX * vec4(vec3(uv, depth) * 2.0 - 1.0, 1.0);
		float world_depth = -view.z / view.w;
		// Walls still occlude character colors, while the outline ignores walls.
		float visible_actor = step(0.5, actor.a) * step(actor_depth - 0.02, world_depth);
		float gray = dot(color, vec3(0.2126, 0.7152, 0.0722));
		color = mix(color, vec3(gray), focus * (1.0 - visible_actor));

		float nearby = max(max(threat_at(uv + vec2(mask_pixel.x, 0.0)),
			threat_at(uv - vec2(mask_pixel.x, 0.0))), max(threat_at(uv + vec2(0.0, mask_pixel.y)),
			threat_at(uv - vec2(0.0, mask_pixel.y))));
		if (threat_at(uv) < 0.25 && nearby > 0.25) {
			vec3 outline = nearby > 0.75 ? vec3(1.0, 0.15, 0.12) : vec3(1.0, 0.78, 0.12);
			color = mix(color, outline, min(1.0, focus * 1.35));
		}
	}
	float edge = smoothstep(0.25, 0.71, length(uv - vec2(0.5)));
	color = mix(color, vec3(0.72, 0.035, 0.025), rage * (0.32 + edge * (0.45 + pulse * 0.28)));
	ALBEDO = color;
	ALPHA = 1.0;
}
