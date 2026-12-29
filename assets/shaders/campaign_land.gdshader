shader_type spatial;
render_mode diffuse_lambert_wrap, specular_disabled;
// One board piece of the campaign map. The skin holds town light, water, forest and closeness to the edge of the territory.

#include "dusk.gdshaderinc"

uniform sampler2D skin : filter_linear_mipmap, repeat_disable;
uniform vec2 skin_half = vec2(200.0, 130.0);
uniform vec3 tint : source_color = vec3(0.5);
uniform vec3 old_tint : source_color = vec3(0.5);
uniform vec2 centre = vec2(0.0);
uniform float wave = 1000.0; // How far the new holder's colour has spread from the centre.
uniform float strength = 1.0; // How strongly the holder colours the land.
uniform float open_ = 0.0; // Can be attacked now.
uniform float chosen = 0.0;

varying vec3 world;
varying flat float wall;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wall = CUSTOM0.r;
}

void fragment() {
	vec2 p = world.xz;
	vec2 uv = p / (2.0 * skin_half) + 0.5;
	vec4 layers = texture(skin, uv);
	float inside = step(abs(uv.x - 0.5), 0.5) * step(abs(uv.y - 0.5), 0.5);
	layers *= inside;
	float broad = texture(noise_map, p * 0.011).r;
	float fine = texture(noise_map, p * 0.075).r;

	vec3 land = mix(vec3(0.105, 0.155, 0.070), vec3(0.235, 0.215, 0.085), smoothstep(0.42, 0.66, broad));
	land *= mix(0.78, 1.20, fine);
	land = mix(land, vec3(0.030, 0.082, 0.045) * mix(0.75, 1.3, fine), layers.b * 0.85);
	land = mix(land, vec3(0.200, 0.170, 0.165), smoothstep(5.0, 9.0, world.y));
	land = mix(land, vec3(0.70, 0.62, 0.66), smoothstep(9.0, 12.5, world.y + (fine - 0.5) * 3.0));

	float gap = distance(p, centre) - wave;
	vec3 holder = mix(tint, old_tint, smoothstep(-3.0, 3.0, gap));
	float front = exp(-abs(gap) * 0.35) * step(wave, 900.0);
	float grey = dot(land, vec3(0.3, 0.55, 0.15));
	vec3 colour = mix(land, holder * (grey * 1.7 + 0.055), 0.60 * strength);

	float edge = pow(layers.a, 2.2);
	float beat = 0.5 + 0.5 * sin(TIME * 2.6);
	float rim = edge * (0.20 + open_ * (0.35 + 0.35 * beat) + chosen * 0.8) * strength;
	vec3 rim_colour = mix(holder, vec3(1.0, 0.72, 0.34), open_ * 0.75);

	float wet = layers.g;
	colour = mix(colour, vec3(0.030, 0.150, 0.200), wet);
	colour *= 1.0 + chosen * 0.35;

	float power = layers.r * (0.70 + 0.4 * fine);
	vec3 glow = LAMP_COLOUR * vec3(1.0, 1.12, 1.1) * (power * 0.72 + power * power * 2.6);

	if (wall > 0.5) {
		colour = mix(vec3(0.050, 0.034, 0.075), holder * 0.16, 0.5 * strength);
		glow = vec3(0.0);
		wet = 0.0;
		rim *= 0.35;
	}
	ALBEDO = colour;
	EMISSION = glow + rim_colour * rim * 0.55 + vec3(0.30, 0.24, 0.42) * wet * 0.20 + tint * front * 1.6 + colour * chosen * 0.10;
	ROUGHNESS = 1.0;
}
