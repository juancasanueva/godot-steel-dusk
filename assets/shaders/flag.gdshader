shader_type spatial;
render_mode cull_disabled, specular_disabled;

instance uniform float side = 0.0;

varying float wave;

void vertex() {
	float x = VERTEX.x;
	wave = sin(x * 1.1 - TIME * 5.0);
	VERTEX.z += wave * 0.09 * x;
	VERTEX.y += sin(x * 0.7 - TIME * 3.0) * 0.03 * x;
}

void fragment() {
	vec3 colour = vec3(0.72, 0.68, 0.80);
	if (side > 1.5) {
		colour = vec3(0.78, 0.04, 0.05);
	} else if (side > 0.5) {
		colour = vec3(0.02, 0.16, 0.80);
	}
	ALBEDO = colour * (0.86 + wave * 0.14);
	EMISSION = colour * 0.38;
	ROUGHNESS = 1.0;
}
