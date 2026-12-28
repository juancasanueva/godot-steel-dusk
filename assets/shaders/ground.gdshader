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
	} else if (code == 4) {
		colour *= mix(0.90, 1.08, fine) * mix(0.95, 1.05, broad);
		glow = 0.92;
	} else if (code == 5) {
		float tile = max(stripes(p.x / 2.4, 0.035), stripes(p.y / 2.4, 0.035));
		colour *= 1.0 - tile * 0.12;
		colour *= mix(0.94, 1.06, broad);
	} else if (code == 7) {
		float a = param.r * PI;
		float along = dot(p, vec2(cos(a), -sin(a)));
		colour *= mix(0.86, 1.12, stripes(along / 11.0, 0.5)) * mix(0.94, 1.06, fine);
	} else if (code == 9 || code == 10) {
		colour *= mix(0.82, 1.12, fine);
	} else if (code == 0 || code == 12) {
		colour *= mix(0.92, 1.07, broad);
	}

	float seen = visibility(p);
	colour *= mix(0.62, 1.0, baked.g);
	vec3 lamp = LAMP_COLOUR * baked.r * lamp_power * glow;
	ALBEDO = veil(colour, seen);
	EMISSION = veil(colour * lamp * 3.6 + lamp * 0.035, mix(0.55, 1.0, seen));
	ROUGHNESS = 1.0;
}
