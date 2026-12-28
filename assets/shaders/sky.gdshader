shader_type sky;

uniform vec3 top : source_color = vec3(0.16, 0.14, 0.34);
uniform vec3 middle : source_color = vec3(0.46, 0.33, 0.56);
uniform vec3 horizon : source_color = vec3(0.93, 0.58, 0.50);
uniform vec3 haze : source_color = vec3(0.44, 0.36, 0.55);

void sky() {
	float h = EYEDIR.y;
	float west = clamp(dot(normalize(EYEDIR.xz + 1e-5), normalize(vec2(-0.8, -0.35))) * 0.5 + 0.5, 0.0, 1.0);
	vec3 low = mix(haze, horizon, pow(west, 1.6));
	vec3 colour = mix(low, middle, smoothstep(0.0, 0.18, h));
	colour = mix(colour, top, smoothstep(0.12, 0.75, h));
	colour = mix(haze, colour, smoothstep(-0.03, 0.03, h));
	vec2 grid = EYEDIR.xz / max(h, 0.05) * 90.0;
	vec2 q = fract(sin(vec2(dot(floor(grid), vec2(127.1, 311.7)), dot(floor(grid), vec2(269.5, 183.3)))) * 43758.5);
	float star = step(0.985, q.x) * smoothstep(0.25, 0.0, length(fract(grid) - 0.5)) * smoothstep(0.2, 0.6, h);
	COLOR = colour + star * 0.6;
}
