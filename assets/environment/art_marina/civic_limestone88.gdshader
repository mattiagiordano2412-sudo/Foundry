shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;
#include "res://assets/world_art_lanterns.gdshaderinc"

// Honed stone. Keep the colored layout in the mesh, rather than multiplying
// it by the old high-contrast cobble texture and turning it into gravel.
varying vec3 site;
void vertex() {
	site=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}
void fragment() {
	vec2 f=fract(site.xz);
	float seam=min(min(f.x,1.-f.x),min(f.y,1.-f.y));
	float grout=1.-smoothstep(.013,.031,seam);
	vec2 p=site.xz;
	float grain=sin(p.x*92.2+sin(p.y*79.7))*sin(p.y*89.4-p.x*47.7);
	float broad=sin(p.x*9.1-p.y*8.6+sin(p.y*21.))*sin(p.y*7.9);
	float distance_fade=1.-smoothstep(11.,52.,distance(site,CAMERA_POSITION_WORLD));
	vec3 stone=COLOR.rgb*(.97+.026*broad+.017*grain*distance_fade);
	ALBEDO=mix(stone,stone*.72,grout*.69);
	ROUGHNESS=.75+.12*grout;
	SPECULAR=.26;
	// These pools come from the placed lamps' shared ground mask.
	// Keep the diffuse outside them cool and keep hotspots below white.
	vec3 spill=foundry_lantern(site);
	float lift=.29+.18*smoothstep(.22,.78,max(ALBEDO.r,max(ALBEDO.g,ALBEDO.b)));
	float pocket=smoothstep(.17,.64,spill.r);
	EMISSION+=spill*lift*pocket;
}
