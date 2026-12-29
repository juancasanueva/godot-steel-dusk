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
		// In a gale the crowns lean over and shake.
		float shake = 1.0 + gale * 1.6;
		VERTEX.x += (sin(phase) + 0.4 * sin(phase * 2.7)) * bend * shake + gale * bend * (3.4 + 1.6 * sin(TIME * 5.3 + origin.x * 0.31));
		VERTEX.z += cos(phase * 0.8) * bend * shake + gale * bend * 0.9 * sin(TIME * 6.7 + origin.z * 0.27);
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
	vec3 up = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
	float white = smoothstep(0.05, 0.65, up.y) * smoothstep(0.02, 0.75, snow_cover) * (1.0 - glow);
	if (sway > 0.0) {
		// Frost dulls the leaves below the snow.
		colour = mix(colour, vec3(dot(colour, vec3(0.3, 0.55, 0.15))) * vec3(1.0, 1.08, 1.05), 0.6 * min(snow_cover * 1.5, 1.0));
	}
	colour *= 1.0 - 0.18 * wet_ground;
	colour = mix(colour, SNOW, white * 0.92);
	vec2 baked = baked_light(mix(origin.xz, world.xz, 0.7));
	float seen = visibility(origin.xz);
	float reach = exp(-max(height - 1.5, 0.0) / 4.5);
	vec3 lamp = LAMP_COLOUR * vec3(1.0, 1.25, 0.8) * baked.r * lamp_power * reach;
	float bank = mist_at(origin.xz, height);
	ALBEDO = veil(colour * cloud_shade(origin.xz), seen) * (1.0 - bank);
	EMISSION = veil(colour * lamp * lamp_gain, mix(0.5, 1.0, seen)) * (1.0 - bank * 0.6) + haze_light.rgb * bank * mix(0.5, 1.0, seen)
		+ COLOR.rgb * glow * 2.4 * tint.a * min(lamp_power + 0.12, 1.0);
	ROUGHNESS = 1.0;
}
