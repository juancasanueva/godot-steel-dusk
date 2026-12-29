shader_type sky;

global uniform sampler2D noise_map : filter_linear_mipmap, repeat_enable;

uniform vec3 top : source_color = vec3(0.16, 0.14, 0.34);
uniform vec3 middle : source_color = vec3(0.46, 0.33, 0.56);
uniform vec3 horizon : source_color = vec3(0.93, 0.58, 0.50);
uniform vec3 haze : source_color = vec3(0.44, 0.36, 0.55);
uniform vec2 glow = vec2(-0.8, -0.35); // Where the sun stands.
uniform float stars = 0.6;
uniform float clouds = 0.0;
uniform float flash = 0.0;
uniform vec2 drift = vec2(0.0);

void sky() {
	float h = EYEDIR.y;
	float west = clamp(dot(normalize(EYEDIR.xz + 1e-5), normalize(glow)) * 0.5 + 0.5, 0.0, 1.0);
	vec3 low = mix(haze, horizon, pow(west, 1.6));
	vec3 colour = mix(low, middle, smoothstep(0.0, 0.18, h));
	colour = mix(colour, top, smoothstep(0.12, 0.75, h));
	if (clouds > 0.01 && h > 0.0) {
		vec2 p = EYEDIR.xz / (h + 0.12) * 0.09 - drift * 4.0;
		float cloud = texture(noise_map, p).r * 0.65 + texture(noise_map, p * 3.1 + 0.37).r * 0.35;
		float cover = smoothstep(0.62 - clouds * 0.42, 0.78 - clouds * 0.34, cloud);
		colour = mix(colour, mix(middle * 1.25, haze * 0.72, smoothstep(0.40, 0.75, cloud)), cover * 0.75 * smoothstep(0.0, 0.10, h));
	}
	colour = mix(haze, colour, smoothstep(-0.03, 0.03, h));
	vec2 grid = EYEDIR.xz / max(h, 0.05) * 90.0;
	vec2 q = fract(sin(vec2(dot(floor(grid), vec2(127.1, 311.7)), dot(floor(grid), vec2(269.5, 183.3)))) * 43758.5);
	float star = step(0.985, q.x) * smoothstep(0.25, 0.0, length(fract(grid) - 0.5)) * smoothstep(0.2, 0.6, h);
	COLOR = colour + star * stars + vec3(0.62, 0.66, 0.95) * flash;
}
