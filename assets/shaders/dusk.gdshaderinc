// Shared look of the world: baked street-lamp light, contact shade, fog of war and the weather. World positions are in metres.

global uniform sampler2D lamp_near : filter_linear, repeat_disable;
global uniform sampler2D lamp_far : filter_linear, repeat_disable;
global uniform sampler2D fog_of_war : filter_linear, repeat_disable;
global uniform sampler2D noise_map : filter_linear_mipmap, repeat_enable;
global uniform float map_play;
global uniform float map_half;
global uniform float lamp_power;
// Set by Dusk from the hour and the weather. All of these are neutral in the clear dusk the game was made in.
global uniform float daylight; // 0 at dusk and at night, 1 at noon.
global uniform float window_light; // Share of the windows that are lit.
global uniform float wet_ground;
global uniform float snow_cover;
global uniform float rainfall;
global uniform float gale;
global uniform float mist;
global uniform float cloud_patches; // Strength of the cloud shadows that drift over the land.
global uniform vec2 cloud_drift;
global uniform vec4 sky_light : source_color;
global uniform vec4 haze_light : source_color;

const vec3 LAMP_COLOUR = vec3(1.0, 0.50, 0.17);
const vec3 SNOW = vec3(0.78, 0.79, 0.85);
const vec3 DUSK_SKY = vec3(0.180, 0.089, 0.274);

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

// How a colour that mirrors the sky changes with the hour. 1 at dusk.
vec3 sky_tone() {
	return min(sky_light.rgb / DUSK_SKY, vec3(5.0));
}

float cloud_shade(vec2 p) {
	if (cloud_patches < 0.01) {
		return 1.0;
	}
	float cloud = textureLod(noise_map, p * 0.00125 - cloud_drift, 1.0).r;
	return 1.0 - cloud_patches * smoothstep(0.50, 0.62, cloud);
}

// Share of the surface that is white. `hold` says how well snow keeps on this kind of ground.
float snow_on(vec2 p, float hold) {
	if (snow_cover < 0.005) {
		return 0.0;
	}
	// Three sizes of noise, so that no pattern repeats when the camera is far away.
	float drift = texture(noise_map, p * 0.0017).r * 0.42 + texture(noise_map, p.yx * 0.0083).r * 0.40 + texture(noise_map, p * 0.071).r * 0.18;
	return smoothstep(drift - 0.17, drift + 0.17, snow_cover * hold * 1.3) * min(0.42 + hold * 0.6, 1.0);
}

// Fog that lies on the ground in slow banks, so that roofs and tree tops look out of it.
float mist_at(vec2 p, float above) {
	if (mist < 0.01) {
		return 0.0;
	}
	float bank = textureLod(noise_map, p * 0.0013 - cloud_drift * 1.1, 0.0).r * 0.62 + textureLod(noise_map, p.yx * 0.0047 + cloud_drift * 1.3, 0.0).r * 0.38;
	return mist * smoothstep(0.30, 0.78, bank + mist * 0.10) * exp(-max(above, 0.0) / 10.0) * 0.66;
}

// Rings of rain drops on water and on wet roads.
float rain_rings(vec2 p) {
	vec2 at = p * 0.62 + vec2(sin(p.y * 0.9), sin(p.x * 0.8)) * 0.55; // Bent, so that no grid shows.
	float sharp = 1.0 - smoothstep(0.06, 0.16, max(fwidth(at.x), fwidth(at.y)));
	if (rainfall < 0.02 || sharp <= 0.0) {
		return 0.0;
	}
	vec2 cell = floor(at);
	float seed = fract(sin(dot(cell, vec2(12.9898, 78.233))) * 43758.5453);
	float age = fract(TIME * 1.3 + seed);
	float turn = floor(TIME * 1.3 + seed);
	vec2 middle = 0.26 + 0.48 * fract(vec2(seed * 17.3 + turn * 0.37, seed * 31.7 + turn * 0.61));
	float gap = abs(length(fract(at) - middle) - age * 0.25);
	return smoothstep(0.055, 0.0, gap) * (1.0 - age) * (1.0 - age) * step(fract(seed * 7.7 + turn * 0.23), rainfall * 0.45) * sharp;
}

vec3 srgb(vec3 c) {
	return c * (c * (c * 0.305306011 + 0.682171111) + 0.012522878);
}

float hash21(vec2 p) {
	p = fract(p * vec2(0.1031, 0.1030));
	p += dot(p, p.yx + 33.33);
	return fract((p.x + p.y) * p.x);
}
