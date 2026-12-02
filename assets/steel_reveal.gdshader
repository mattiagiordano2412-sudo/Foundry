shader_type spatial;

uniform float hidden_length = 0.244;
uniform float visible_tip = 0.247;
varying float blade_distance;

void vertex() {
	blade_distance = VERTEX.y;
}

void fragment() {
	if (blade_distance < hidden_length || blade_distance > visible_tip) {
		discard;
	}
	ALBEDO = vec3(0.65, 0.72, 0.80);
	METALLIC = 0.79;
	ROUGHNESS = 0.26;
	SPECULAR = 0.6;
}
