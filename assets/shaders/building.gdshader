shader_type spatial;
render_mode diffuse_lambert_wrap, specular_disabled;

#include "dusk.gdshaderinc"

// One texel per building id: collapse, damage, ground height, visible share.
global uniform sampler2D building_state : filter_nearest, repeat_disable;

varying vec3 world;
varying float above;
varying float damage;
varying float fallen;
varying flat vec4 paint;
varying flat vec4 param;

void vertex() {
	paint = CUSTOM0;
	param = CUSTOM1;
	int id = int(param.r * 255.0 + 0.5) + int(param.g * 255.0 + 0.5) * 256;
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	damage = 0.0;
	fallen = 0.0;
	above = 30.0;
	if (id > 0) {
		vec4 state = texelFetch(building_state, ivec2(id & 255, id >> 8), 0);
		above = VERTEX.y - state.b;
		damage = state.g;
		fallen = state.r;
		if (state.a < 1.0) {
			// Cut open so that the player can see what stands behind. A trace of the height above the cut stays:
			// chimneys, roof boxes and towers would otherwise lie in the plane of the roof and flicker.
			float cut = 5.0 + 380.0 * state.a * state.a * state.a;
			VERTEX.y = state.b + min(above, cut) + max(above - cut, 0.0) * 0.01;
			above = VERTEX.y - state.b;
		}
		if (fallen > 0.0) {
			float n = hash21(floor(VERTEX.xz * 1.7) + 3.1);
			float m = hash21(floor(VERTEX.zx * 0.9) + 9.7);
			float rubble = min(max(above, 0.0), 0.6 + n * 3.4);
			VERTEX.y = state.b + mix(above, rubble, fallen * fallen);
			VERTEX.xz += (vec2(n, m) - 0.5) * 3.2 * fallen * step(1.0, above);
		}
	}
}

float bar(float x, float lo, float hi, float w) {
	return smoothstep(lo - w, lo + w, x) * smoothstep(hi + w, hi - w, x);
}

void fragment() {
	int material = int(paint.a * 255.0 + 0.5);
	int packed_style = int(param.b * 255.0 + 0.5);
	int style = packed_style & 7;
	bool shops = (packed_style & 8) != 0;
	vec3 colour = srgb(paint.rgb);
	vec3 light = vec3(0.0);
	vec3 normal_world = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
	float seed = param.a * 255.0;
	vec2 fw = max(fwidth(UV), vec2(1e-4));

	if (material == 0 && style > 0) {
		vec2 cell = floor(UV);
		vec2 f = fract(UV);
		vec2 size_x = vec2(0.27, 0.73);
		vec2 size_y = vec2(0.30, 0.78);
		float lit_share = 0.27;
		vec3 glass = vec3(0.045, 0.042, 0.085);
		float group = 1.0;
		if (style == 2) {
			size_x = vec2(0.03, 0.97);
			size_y = vec2(0.32, 0.82);
			group = 3.0;
			lit_share = 0.20;
			glass = vec3(0.030, 0.030, 0.068);
		} else if (style == 3) {
			size_x = vec2(0.05, 0.95);
			size_y = vec2(0.07, 0.95);
			group = 2.0;
			lit_share = 0.17;
			glass = vec3(0.052, 0.064, 0.125);
		} else if (style == 4) {
			size_x = vec2(0.2, 0.8);
			size_y = vec2(0.52, 0.80);
			lit_share = 0.22;
		} else if (style == 5) {
			size_x = vec2(0.36, 0.64);
			size_y = vec2(0.18, 0.92);
			lit_share = 0.55;
		}
		bool shopfront = shops && cell.y < 1.0 && UV.y >= 0.0;
		if (shopfront) {
			size_x = vec2(0.05, 0.95);
			size_y = vec2(0.10, 0.80);
			lit_share = 0.62;
			group = 2.0;
		}
		lit_share *= window_light;
		vec2 key = vec2(floor(cell.x / group), cell.y) + vec2(seed * 1.37, seed * 0.71) + floor(world.xz * 0.02) * 7.0;
		float roll = hash21(key + floor(normal_world.xz * 3.0));
		float lit = step(roll, lit_share) * (1.0 - smoothstep(0.1, 0.5, damage));
		float window = bar(f.x, size_x.x, size_x.y, fw.x * 0.6) * bar(f.y, size_y.x, size_y.y, fw.y * 0.6);
		float frame = bar(f.x, size_x.x - 0.045, size_x.y + 0.045, fw.x * 0.6) * bar(f.y, size_y.x - 0.05, size_y.y + 0.04, fw.y * 0.6);
		float share = (size_x.y - size_x.x) * (size_y.y - size_y.x);
		float blur = smoothstep(0.45, 1.3, max(fw.x, fw.y));
		window = mix(window, share, blur);
		frame = mix(frame, share, blur);
		float ground_floor = step(0.0, UV.y);
		window *= ground_floor;
		frame *= ground_floor;
		float cross_bar = 1.0;
		if (style == 1 && !shopfront) {
			cross_bar = 1.0 - (1.0 - smoothstep(0.012, 0.012 + fw.x, abs(f.x - 0.5))) * 0.45 * (1.0 - blur);
		}
		vec3 warm = mix(vec3(0.95, 0.56, 0.20), vec3(0.98, 0.74, 0.36), hash21(key.yx + 5.0));
		if (shopfront) {
			warm = mix(vec3(1.0, 0.58, 0.22), vec3(1.0, 0.78, 0.44), hash21(key + 2.0));
		}
		colour = mix(colour, colour * 1.22 + 0.035, frame * (style == 3 ? 0.2 : 0.8));
		glass = mix(glass, sky_light.rgb * 0.42 + 0.02, daylight * 0.7);
		colour = mix(colour, glass * (0.8 + 0.9 * hash21(key + 11.0)), window);
		light += warm * window * lit * cross_bar * mix(0.62, 1.05, hash21(key + 17.0)) * (shopfront ? 1.15 : 1.0) * (1.0 - 0.45 * daylight);
	} else if (material == 2) {
		float row = fract(UV.y / 0.62);
		float fade = 1.0 - smoothstep(0.15, 0.55, fw.y / 0.62);
		colour *= 1.0 - 0.16 * smoothstep(0.62, 1.0, row) * fade;
		vec2 dormer = floor(UV / vec2(4.2, 3.4));
		vec2 q = fract(UV / vec2(4.2, 3.4));
		float chance = hash21(dormer + seed);
		if (chance < 0.2 && style == 0) {
			float pane = bar(q.x, 0.38, 0.62, fw.x * 0.3) * bar(q.y, 0.34, 0.66, fw.y * 0.3);
			colour = mix(colour, vec3(0.05, 0.05, 0.09), pane);
			light += vec3(1.0, 0.76, 0.42) * pane * step(chance, 0.09 * window_light) * (1.0 - fallen);
		}
	} else if (material == 4) {
		vec2 q = fract(UV);
		vec2 w = fw * 0.8;
		float grid = 1.0 - bar(q.x, 0.045, 0.955, w.x) * bar(q.y, 0.045, 0.955, w.y);
		grid = mix(grid, 0.17, smoothstep(0.4, 1.0, max(fw.x, fw.y)));
		colour = mix(colour, vec3(0.42, 0.46, 0.66), grid * 0.8);
		float sheen = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
		colour += vec3(0.10, 0.10, 0.22) * sheen;
	} else if (material == 6) {
		float sheen = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
		colour += vec3(0.30, 0.22, 0.36) * sheen;
	} else if (material == 1) {
		colour *= mix(0.94, 1.06, texture(noise_map, world.xz * 0.02).r);
	}

	colour = mix(colour, vec3(0.055, 0.045, 0.055), clamp(damage * 0.55 * smoothstep(0.25, 0.7, texture(noise_map, world.xz * 0.05 + world.y * 0.03).r + damage * 0.35), 0.0, 0.8));
	if (fallen > 0.02) {
		float grit = texture(noise_map, world.xz * 0.11 + world.y * 0.07).r;
		colour = mix(colour, mix(vec3(0.17, 0.14, 0.15), vec3(0.42, 0.34, 0.32), grit), fallen * 0.85);
		light *= 1.0 - fallen;
	}

	float open_sky = smoothstep(0.25, 0.65, normal_world.y);
	colour *= 1.0 - 0.32 * wet_ground * open_sky;
	float white = snow_on(world.xz, material == 4 || material == 6 ? 0.6 : 1.7) * open_sky * (1.0 - 0.6 * fallen);
	colour = mix(colour, SNOW, white);
	light *= 1.0 - white;

	vec2 baked = baked_light(world.xz + normal_world.xz * 1.6);
	float reach = exp(-max(above, 0.0) / 5.5);
	vec3 lamp = LAMP_COLOUR * baked.r * lamp_power * reach;
	float seen = visibility(world.xz + normal_world.xz * 3.0);
	colour *= mix(0.74, 1.0, smoothstep(0.0, 7.0, above)) * cloud_shade(world.xz);
	float bank = mist_at(world.xz, above);
	ALBEDO = veil(colour, mix(0.25, 1.0, seen)) * (1.0 - bank);
	EMISSION = veil(colour * lamp * 2.8 + light, mix(0.5, 1.0, seen)) * (1.0 - bank * 0.6) + haze_light.rgb * bank * mix(0.5, 1.0, seen);
	ROUGHNESS = 1.0;
}
