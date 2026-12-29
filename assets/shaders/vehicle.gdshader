shader_type spatial;
render_mode diffuse_lambert_wrap, specular_schlick_ggx;

#include "dusk.gdshaderinc"

instance uniform vec4 team : source_color = vec4(0.3, 0.64, 1.0, 1.0);
instance uniform float burnt = 0.0;
instance uniform float flash = 0.0;
instance uniform float scroll = 0.0;
instance uniform float selected = 0.0;

varying vec3 world;
varying vec3 centre;

void vertex() {
	// Track pads carry their travel direction, scaled by the pad pitch, in UV2.
	float pitch = length(UV2);
	if (pitch > 0.001 && pitch < 1.0) {
		VERTEX += vec3(0.0, UV2.y, -UV2.x) * (fract(scroll / pitch) - 0.5);
	}
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	centre = MODEL_MATRIX[3].xyz;
}

void fragment() {
	vec3 colour = COLOR.rgb;
	float lampglow = 0.0;
	if (COLOR.a < 0.25) {
		lampglow = 1.0 - burnt;
	} else if (COLOR.a < 0.75) {
		colour *= team.rgb;
	}
	if (UV.y >= 0.0 && UV.x >= 0.0) {
		float pad = abs(fract((UV.y + scroll) / 0.42) - 0.5) * 2.0;
		colour *= mix(0.45, 1.25, smoothstep(0.25, 0.45, pad));
	}
	float char_ = texture(noise_map, world.xz * 0.09 + world.y * 0.13).r;
	colour = mix(colour, mix(vec3(0.018, 0.014, 0.018), vec3(0.075, 0.045, 0.035), char_), burnt * 0.94);
	vec3 up = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
	float white = smoothstep(0.55, 0.9, up.y) * snow_cover * smoothstep(0.35, 0.65, texture(noise_map, world.xz * 0.05 + world.y * 0.21).r + snow_cover * 0.25);
	colour = mix(colour, SNOW * 0.8, white * 0.30 * (1.0 - burnt) * (1.0 - lampglow));
	vec2 baked = baked_light(world.xz);
	vec3 lamp = LAMP_COLOUR * vec3(1.0, 1.15, 1.2) * baked.r * lamp_power * exp(-max(world.y - centre.y, 0.0) / 9.0);
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALBEDO = colour * 1.3;
	EMISSION = colour * lamp * 2.2 + COLOR.rgb * lampglow * 2.6 + vec3(0.50, 0.40, 0.72) * mix(vec3(1.0), sky_tone(), 0.5) * rim * 0.16 * (1.0 - burnt)
		+ vec3(1.0, 0.85, 0.7) * flash * 0.55 + team.rgb * rim * selected * 0.12;
	ROUGHNESS = mix(0.62, 0.34, wet_ground);
	SPECULAR = mix(0.25, 0.6, wet_ground) * (1.0 - burnt);
}
