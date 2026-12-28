// Shared dusk look: baked street-lamp light, contact shade and fog of war. World positions are in metres.

global uniform sampler2D lamp_near : filter_linear, repeat_disable;
global uniform sampler2D lamp_far : filter_linear, repeat_disable;
global uniform sampler2D fog_of_war : filter_linear, repeat_disable;
global uniform sampler2D noise_map : filter_linear_mipmap, repeat_enable;
global uniform float map_play;
global uniform float map_half;
global uniform float lamp_power;

const vec3 LAMP_COLOUR = vec3(1.0, 0.50, 0.17);

// x: lamp light, y: contact shade (1 is open ground)
vec2 baked_light(vec2 p) {
	vec2 a = abs(p);
	if (max(a.x, a.y) < map_play - 1.0) {
		return textureLod(lamp_near, p / (2.0 * map_play) + 0.5, 0.0).rg;
	}
	return textureLod(lamp_far, p / (2.0 * map_half) + 0.5, 0.0).rg;
}

float visibility(vec2 p) {
	vec2 a = abs(p);
	float edge = smoothstep(map_play - 2.0, map_play + 26.0, max(a.x, a.y));
	float seen = textureLod(fog_of_war, clamp(p / (2.0 * map_play) + 0.5, 0.0, 1.0), 0.0).r;
	return mix(seen, 0.62, edge);
}

// Unseen ground turns darker and bluer instead of black, so the city keeps its look.
vec3 veil(vec3 colour, float seen) {
	float grey = dot(colour, vec3(0.3, 0.55, 0.15));
	return mix(mix(vec3(grey), colour, 0.55) * vec3(0.50, 0.50, 0.68), colour, seen);
}

vec3 srgb(vec3 c) {
	return c * (c * (c * 0.305306011 + 0.682171111) + 0.012522878);
}

float hash21(vec2 p) {
	p = fract(p * vec2(0.1031, 0.1030));
	p += dot(p, p.yx + 33.33);
	return fract((p.x + p.y) * p.x);
}
