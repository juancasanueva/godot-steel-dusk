shader_type spatial;
render_mode diffuse_lambert_wrap, specular_disabled;

#include "dusk.gdshaderinc"

varying vec3 world;
varying flat vec4 paint;
varying flat vec4 param;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	paint = CUSTOM0;
	param = CUSTOM1;
}

// Anti-aliased repeating stripe that fades to its average when it gets smaller than a pixel.
float stripes(float x, float duty) {
	float w = fwidth(x);
	float d = abs(fract(x) - 0.5) * 2.0;
	float line = smoothstep(duty + w * 2.0, duty - w * 2.0, d);
	return mix(line, duty, smoothstep(0.35, 1.0, w));
}

void fragment() {
	int code = int(paint.a * 255.0 + 0.5);
	vec3 colour = srgb(paint.rgb);
	vec2 p = world.xz;
	vec2 baked = baked_light(p);
	float broad = texture(noise_map, p * 0.0031).r;
	float fine = texture(noise_map, p * 0.037).r;
	float glow = 1.0;
	float hold = 1.0; // How well snow keeps here.
	float hard = 0.0; // Whether water stands here and shines.
	float relief = 1.0; // Furrows that still show under snow.

	if (code == 1) {
		colour *= mix(0.74, 1.22, broad) * mix(0.90, 1.10, fine);
		colour = mix(colour, colour * vec3(1.35, 1.12, 0.72), smoothstep(0.58, 0.8, broad) * 0.5);
	} else if (code == 2) {
		colour *= mix(0.72, 1.15, fine);
	} else if (code == 3) {
		float a = param.r * PI;
		vec2 along = vec2(cos(a), -sin(a));
		float across = dot(p, vec2(-along.y, along.x)) + (fine - 0.5) * 0.35;
		float row = stripes(across / 1.7, 0.5);
		float tram = stripes(across / 21.0, 0.05);
		colour *= mix(0.80, 1.14, row) * mix(0.86, 1.14, broad);
		colour = mix(colour, colour * 0.62, tram);
		relief = mix(0.90, 1.0, row) * mix(1.0, 0.86, tram);
	} else if (code == 4) {
		colour *= mix(0.90, 1.08, fine) * mix(0.95, 1.05, broad);
		glow = 0.92;
		hold = 0.62;
		hard = 1.0;
	} else if (code == 5) {
		float tile = max(stripes(p.x / 2.4, 0.035), stripes(p.y / 2.4, 0.035));
		colour *= 1.0 - tile * 0.12;
		colour *= mix(0.94, 1.06, broad);
		hold = 0.80;
		hard = 0.75;
	} else if (code == 6) {
		hold = 0.55;
		hard = 0.6;
	} else if (code == 7) {
		float a = param.r * PI;
		float along = dot(p, vec2(cos(a), -sin(a)));
		colour *= mix(0.86, 1.12, stripes(along / 11.0, 0.5)) * mix(0.94, 1.06, fine);
	} else if (code == 9 || code == 10) {
		colour *= mix(0.82, 1.12, fine);
		hold = 0.75;
	} else if (code == 0 || code == 12) {
		colour *= mix(0.92, 1.07, broad);
	}

	float seen = visibility(p);
	vec3 shine = vec3(0.0);
	if (wet_ground > 0.01) {
		// Puddles collect in the hollows of hard ground. Lamps and sky stand in them upside down.
		float hollow = texture(noise_map, p * 0.021).r * 0.7 + fine * 0.3;
		float puddle = smoothstep(0.56, 0.36, hollow + 0.18 * (1.0 - wet_ground)) * hard;
		float film = wet_ground * hard * mix(0.40, 1.0, puddle);
		vec3 view = (INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz;
		vec2 away = -view.xz / max(view.y, 0.30);
		float mirrored = max(max(baked_light(p + away * 2.0).r * 0.7, baked_light(p + away * 4.5).r * 0.9), baked_light(p + away * 7.0).r);
		float fresnel = pow(1.0 - clamp(view.y, 0.0, 1.0), 2.0);
		float rings = rain_rings(p) * hard;
		colour *= mix(1.0, mix(0.72, 0.50, film), wet_ground);
		shine = (sky_light.rgb * (0.07 + 0.50 * fresnel) + LAMP_COLOUR * mirrored * mirrored * lamp_power * 0.42) * film;
		shine += (sky_light.rgb * 0.32 + 0.010) * rings * wet_ground;
	}
	float white = snow_on(p, hold);
	if (white > 0.0) {
		colour = mix(colour, SNOW * relief * mix(0.88, 1.05, fine) * mix(0.92, 1.04, broad), white);
		glow *= mix(1.0, 0.42, white);
	}
	colour *= mix(0.62, 1.0, baked.g) * cloud_shade(p);
	vec3 lamp = LAMP_COLOUR * baked.r * lamp_power * glow;
	float bank = mist_at(p, 0.0);
	ALBEDO = veil(colour, seen) * (1.0 - bank);
	EMISSION = veil(colour * lamp * 3.6 + lamp * 0.035 + shine, mix(0.55, 1.0, seen)) * (1.0 - bank * 0.6) + haze_light.rgb * bank * mix(0.55, 1.0, seen);
	ROUGHNESS = 1.0;
}
