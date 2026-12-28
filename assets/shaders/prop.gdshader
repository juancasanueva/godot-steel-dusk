shader_type spatial;
render_mode diffuse_lambert_wrap, specular_disabled;

#include "dusk.gdshaderinc"

uniform float sway = 0.0;
uniform float lamp_gain = 2.2;

varying vec3 world;
varying float height;
varying vec4 tint;
varying flat vec3 origin;

void vertex() {
	tint = INSTANCE_CUSTOM;
	origin = MODEL_MATRIX[3].xyz;
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	height = world.y - origin.y;
	if (sway > 0.0) {
		float phase = TIME * 1.1 + origin.x * 0.13 + origin.z * 0.17;
		float bend = sway * max(VERTEX.y - 1.5, 0.0) * 0.012;
		VERTEX.x += (sin(phase) + 0.4 * sin(phase * 2.7)) * bend;
		VERTEX.z += cos(phase * 0.8) * bend;
	}
}

void fragment() {
	vec3 colour = COLOR.rgb;
	float glow = 0.0;
	if (COLOR.a > 0.75) {
		colour *= tint.rgb;
	} else if (COLOR.a < 0.25) {
		glow = 1.0;
	}
	vec2 baked = baked_light(mix(origin.xz, world.xz, 0.7));
	float seen = visibility(origin.xz);
	float reach = exp(-max(height - 1.5, 0.0) / 4.5);
	vec3 lamp = LAMP_COLOUR * vec3(1.0, 1.25, 0.8) * baked.r * lamp_power * reach;
	ALBEDO = veil(colour, seen);
	EMISSION = veil(colour * lamp * lamp_gain, mix(0.5, 1.0, seen)) + COLOR.rgb * glow * 2.4 * tint.a;
	ROUGHNESS = 1.0;
}
