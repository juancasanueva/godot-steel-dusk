shader_type spatial;
render_mode specular_disabled;

#include "dusk.gdshaderinc"

varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = world.xz;
	float a = texture(noise_map, p * 0.0065 + vec2(TIME * 0.006, TIME * 0.004)).r;
	float b = texture(noise_map, p * 0.0115 - vec2(TIME * 0.007, -TIME * 0.005)).r;
	float ripple = (a + b) - 1.0;
	float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	vec3 deep = vec3(0.018, 0.085, 0.120);
	vec3 shallow = vec3(0.045, 0.170, 0.205);
	vec3 colour = mix(deep, shallow, clamp(0.5 + ripple * 1.6, 0.0, 1.0));
	float crest = smoothstep(0.24, 0.32, ripple);
	vec3 sky = mix(vec3(0.36, 0.25, 0.46), vec3(0.75, 0.46, 0.46), clamp(ripple + 0.4, 0.0, 1.0));
	vec2 baked = baked_light(p + vec2(ripple * 9.0, ripple * 14.0));
	float seen = visibility(p);
	ALBEDO = veil(colour + crest * 0.05, seen);
	EMISSION = veil(sky * (0.05 + fresnel * 0.55) + LAMP_COLOUR * baked.r * lamp_power * 0.55, mix(0.55, 1.0, seen));
	ROUGHNESS = 1.0;
}
