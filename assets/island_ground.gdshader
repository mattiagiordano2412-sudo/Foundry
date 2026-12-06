shader_type spatial;
render_mode diffuse_burley;

#include "res://assets/weather/surface.gdshaderinc"

#include "res://assets/world_art_lanterns.gdshaderinc"

uniform sampler2D terrain_detail : repeat_enable, filter_linear_mipmap;

uniform bool dense_detail = false;
// Regional terrain collision retains the entire heightfield. Hide the deep
// seabed from the opaque sea pass so it cannot z-fight at island-view ranges.
uniform float underwater_cutoff = -10000.0;

uniform sampler2D urban_fabric_map : filter_linear, repeat_disable;
uniform bool urban_fabric_enabled = false;

varying vec3 world;
varying float upness;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	upness = abs(normalize(MODEL_NORMAL_MATRIX * NORMAL).y);
}

void fragment() {
	if (world.y < underwater_cutoff) { discard; }
	vec2 p = world.xz;
	vec4 material = texture(terrain_detail, (p + world.y * vec2(0.11, 0.26)) * 0.145);
	float macro_shape = sin(p.x*.071+p.y*.028+sin(p.y*.039)*2.1)*cos(p.y*.083-p.x*.035)
		*.63+sin(p.x*.022-p.y*.016)*.37;
	float plant_mask = smoothstep(0.008, 0.095, COLOR.g - COLOR.r);
	float beach_mask = smoothstep(0.07, 0.18, COLOR.r - COLOR.g) * smoothstep(0.46, 0.66, COLOR.r) * (1.0-smoothstep(2.3, 5.2, world.y));
	float rock_mask = max(1.0 - smoothstep(0.65, 0.89, upness), smoothstep(55.0, 122.0, world.y));
	float relief = mix(mix(material.r, material.g, plant_mask), material.b, rock_mask);
	relief = mix(relief, material.a, beach_mask);
	vec3 pigment = pow(COLOR.rgb, vec3(1.14));
	vec3 variation = mix(vec3(0.79, 0.79, 0.72), vec3(1.15, 1.18, 1.12), relief);
	variation = mix(variation, vec3(.91+(relief-.5)*.23), beach_mask);
	ALBEDO = pigment * variation * (1.0 + macro_shape * (0.025 + plant_mask * 0.049));
	if (dense_detail) {
		// Use a second filtered footprint for close material, not more terrain
		// meshes. Broad variation and the fine pattern use incommensurate axes.
		vec2 repeat_axis = mat2(vec2(.866,.5),vec2(-.5,.866)) * p;
		vec4 fine = texture(terrain_detail, repeat_axis * (1.29 + rock_mask * .19));
		float shaped = smoothstep(.16,.88,material.r * .61 + material.g * .39);
		float moisture = .5+.5*sin(p.x*.045+cos(p.y*.058))*cos(p.y*.038+p.x*.027);
		float scrub = plant_mask * (1.-rock_mask) * (1.-beach_mask);
		float ground_patches = smoothstep(.35,.68,shaped*.68+moisture*.32);
		vec3 soil = mix(vec3(1.11,.93,.72),vec3(.85,1.08,.83),ground_patches);
		vec3 crumbled = mix(vec3(.82,.83,.85),vec3(1.22,1.18,1.12),smoothstep(.2,.82,fine.b));
		// Irregular ripples only where sand is exposed; do not make a
		// uniform wallpaper of the whole Lido with a single sine direction.
		float drift = sin(p.x*.095+p.y*.037)+cos(p.y*.136-p.x*.06);
		float dry_dune = smoothstep(.20,.79,material.a*.59+moisture*.41);
		float rippled = .5+.5*cos(repeat_axis.y*9.7+4.4*material.a+drift*1.12);
		float trough = (rippled-.5)*.24*dry_dune;
		vec3 damp_sand = vec3(.87,.86,.81)+(fine.a-.5)*.12;
		vec3 dry_sand = vec3(1.08,1.04,.97)+(fine.a-.5)*.17;
		vec3 sand = mix(damp_sand,dry_sand,dry_dune)+trough;
		ALBEDO *= mix(vec3(.85+fine.r*.33),soil,scrub*.65);
		ALBEDO *= mix(vec3(1.),crumbled,rock_mask*.67);
		ALBEDO *= mix(vec3(1.),sand,beach_mask*.76);
	}
	float urban = 0.;
	if (urban_fabric_enabled && world.y > .56) {
		vec2 district_uv=(p+vec2(2048.,1792.))/vec2(4096.,3584.);
		vec3 ground_use=texture(urban_fabric_map,district_uv).rgb;
		urban=smoothstep(.15,.83,ground_use.r)*smoothstep(.56,.94,world.y);
		if (urban>.002) {
			float material_code=ground_use.g;
			vec2 courses=vec2(p.x*.81,p.y*.82);
			courses.x+=mod(floor(courses.y),2.0)*.5;
			vec2 grain_uv=p*.38+material.rg*.072;
			vec3 stone_sample=texture(terrain_detail,grain_uv).rgb;
			vec2 joint=abs(fract(courses)-.5);
			float seam=smoothstep(.465,.495,max(joint.x,joint.y));
			vec3 north=vec3(.48,.45,.40);
			vec3 west=vec3(.67,.60,.48);
			vec3 city_mix=mix(north,west,smoothstep(.29,.80,material_code));
			city_mix*=.83+.18*stone_sample.r+.08*stone_sample.b;
			city_mix=mix(city_mix,city_mix*.64,seam*(.48-.24*smoothstep(18.,175.,distance(CAMERA_POSITION_WORLD,world))));
			ALBEDO=mix(ALBEDO,city_mix,urban);
		}
	}
	ROUGHNESS = mix(0.87 + material.r * 0.12,.77,urban);
	SPECULAR = 0.22;
	wx_ground(world,upness,.28,abs(dot(normalize(NORMAL),normalize(VIEW))),ALBEDO,ROUGHNESS,SPECULAR);
	EMISSION += foundry_lantern(world) * (.122) * (.55 + .45 * max(ALBEDO.r, max(ALBEDO.g, ALBEDO.b)));
}
