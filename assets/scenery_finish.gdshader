shader_type spatial;
render_mode diffuse_burley;

#include "res://assets/finish_library.gdshaderinc"

global uniform vec4 foundry_weather_wind;
global uniform vec4 foundry_weather_surface;
global uniform float foundry_weather_snowline;

#include "res://assets/world_art_lanterns.gdshaderinc"
#include "res://assets/world_art_coat.gdshaderinc"

uniform sampler2D finish_detail : repeat_enable, filter_linear_mipmap;
uniform vec4 base_color : source_color = vec4(1.0);
uniform int finish = 0;
uniform bool instanced_finish = false;
uniform bool lamp_finish = false;

varying vec3 world;
varying vec3 axes;
varying flat int surface_type;
varying flat float practical_lamp;
varying flat vec3 window_anchor;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	axes = MODEL_NORMAL_MATRIX * NORMAL;
	window_anchor=MODEL_MATRIX[3].xyz;
	surface_type = instanced_finish ? int(round(INSTANCE_CUSTOM.x * 5.0)) : finish;
	practical_lamp = instanced_finish ? INSTANCE_CUSTOM.y : (lamp_finish ? 1. : 0.);
	if (surface_type==3 && foundry_weather_wind.z>.20) {
		// Moving crown tips, not a moving trunk or physics collider.
		float wave = sin(world.x*.25+world.z*.19-foundry_weather_wind.w*2.35)
			*.48+sin(world.x*.059-world.z*.097-foundry_weather_wind.w*1.14)*.52;
		float strength=smoothstep(.22,.97,foundry_weather_wind.z);
		vec3 anchor=MODEL_MATRIX[3].xyz;
		float flex=smoothstep(.26,2.4,world.y-anchor.y);
		vec3 movement=vec3(foundry_weather_wind.x,0.,foundry_weather_wind.y)*wave*strength*.19*flex;
		vec3 x_axis=MODEL_MATRIX[0].xyz;
		vec3 z_axis=MODEL_MATRIX[2].xyz;
		VERTEX.x+=dot(movement,x_axis)/max(.001,dot(x_axis,x_axis));
		VERTEX.z+=dot(movement,z_axis)/max(.001,dot(z_axis,z_axis));
	}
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
	if (surface_type != 3 && surface_type != 5) {
		int family = surface_type==4 ? 3 : surface_type;
		float detail_fade=1.-smoothstep(24.,80.,length(CAMERA_POSITION_WORLD-world));
		vec2 repeat_uv=coordinates*(surface_type==2 ? vec2(.80,.41) : vec2(surface_type==1 ? .40:.60));
		vec4 shell=foundry_finish(repeat_uv,family);
		float grain = (shell.b-.50)*(surface_type==2 ? .53 : (surface_type==4 ? .25 : .37));
		ALBEDO=base_color.rgb*pigment*shading*(1.+grain*(.58+.42*detail_fade)+(relief-.5)*.10);
		ROUGHNESS=clamp(shell.a+(surface_type==4 ? .05:.015),.30,.98);
		SPECULAR=surface_type==4 ? .54 : (surface_type==2 ? .35 : .29);
		METALLIC=surface_type==4 ? .16 : .0;
		NORMAL=foundry_relief_normal(normalize(NORMAL),VERTEX,repeat_uv,
			(shell.rg*2.-1.)*detail_fade*(surface_type==4 ? .37 : (surface_type==1 ? .57 : .43)));
	}
	if (surface_type==3 || surface_type==1) {
		float snow=foundry_weather_surface.y*smoothstep(foundry_weather_snowline-8.,foundry_weather_snowline+19.,world.y);
		float settled=snow*smoothstep(.45,.87,normalize(axes).y)*smoothstep(.15,.80,detail.a);
		ALBEDO=mix(ALBEDO,vec3(.76,.83,.88),settled*.76);
	}
	if ((surface_type==0 || surface_type==1) && distance(CAMERA_POSITION_WORLD,world)<70.) {
		vec3 coat = exterior_grain(coordinates*.67,surface_type==0 ? vec2(0.,0.) : vec2(1.,0.));
		float glaze = dot(coat,vec3(.2126,.7152,.0722));
		ALBEDO *= 1.0+(glaze-.76)*.27;
	}
	if (surface_type == 5) {
		float reflection = pow(1.0-abs(dot(normalize(NORMAL),normalize(VIEW))),2.0);
		vec3 reflection_ray=normalize((INV_VIEW_MATRIX*vec4(reflect(-normalize(VIEW),normalize(NORMAL)),0.)).xyz);
		float cloud_height=smoothstep(-.14,.67,reflection_ray.y);
		vec3 reflected_sky=ALBEDO*.55+mix(vec3(.04,.12,.17),vec3(.20,.36,.48),cloud_height);
		reflected_sky=mix(reflected_sky,vec3(.16,.17,.32),foundry_architecture_night.x*.61);
		ALBEDO = mix(ALBEDO,reflected_sky,.15 + reflection*.55);
		float house=fract(sin(dot(mod(floor(window_anchor.xz/8.5),127.),vec2(71.1,29.3)))*21873.2);
		float pane=fract(sin(dot(mod(floor(window_anchor*.78),173.),vec3(19.73,37.16,63.41)))*40912.0);
		float occupied=smoothstep(.33,.67,house*.61+pane*.39-foundry_architecture_night.y*.16);
		float window_glow=foundry_architecture_night.x*occupied;
		float shaded_top=smoothstep(.18,.93,UV.y);
		vec3 amber=mix(vec3(.91,.53,.27),vec3(1.,.79,.44),house);
		ALBEDO=mix(ALBEDO,amber,window_glow*.72);
		EMISSION=ALBEDO*.065+amber*window_glow*(.59+.24*shaded_top);
		ROUGHNESS = .25;
		SPECULAR = .56;
	}
	if (practical_lamp > .5) {
		float power = smoothstep(.08,.74,foundry_architecture_night.x);
		ALBEDO = vec3(.98,.82,.50);
		EMISSION += vec3(1.,.61,.26)*power*1.72;
	}
	EMISSION += foundry_lantern(world) * (.21) * (.55 + .45 * max(ALBEDO.r, max(ALBEDO.g, ALBEDO.b)));
}
