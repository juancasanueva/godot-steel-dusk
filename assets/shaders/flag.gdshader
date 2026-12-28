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
	vec2 p = (UV - 0.5) * vec2(1.64, 1.0);
	if (side > 1.5) {
		colour = UV.y < 0.333 ? vec3(0.92) : (UV.y < 0.667 ? vec3(0.03, 0.12, 0.62) : vec3(0.78, 0.04, 0.05));
	} else if (side > 0.5) {
		colour = vec3(0.012, 0.07, 0.36);
		vec2 q = abs(p);
		float star = q.x * q.y * 26.0 + max(q.x, q.y) * 1.0;
		float ring = abs(length(p) - 0.27);
		colour = mix(colour, vec3(0.95), max(step(star, 0.36), step(ring, 0.014)));
	}
	ALBEDO = colour * (0.86 + wave * 0.14);
	EMISSION = colour * 0.38;
	ROUGHNESS = 1.0;
}
