shader_type spatial;
render_mode specular_disabled;

global uniform sampler2D noise_map : filter_linear_mipmap, repeat_enable;

varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = world.xz;
	float a = texture(noise_map, p * 0.0075 + vec2(TIME * 0.004, TIME * 0.003)).r;
	float b = texture(noise_map, p * 0.0190 - vec2(TIME * 0.005, -TIME * 0.004)).r;
	float ripple = a + b - 1.0;
	ALBEDO = mix(vec3(0.014, 0.050, 0.085), vec3(0.036, 0.120, 0.160), clamp(0.45 + ripple * 0.9, 0.0, 1.0)) * 0.8 + smoothstep(0.26, 0.40, ripple) * 0.012;
	EMISSION = mix(vec3(0.36, 0.25, 0.46), vec3(0.75, 0.46, 0.46), clamp(ripple + 0.4, 0.0, 1.0)) * 0.030;
	ROUGHNESS = 1.0;
}
