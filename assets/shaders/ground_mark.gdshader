shader_type spatial;
render_mode unshaded, shadows_disabled, depth_draw_never, cull_disabled;
// Rings and marks drawn on the ground. style 0: selection ring, 1: capture zone, 2: target zone, 3: shockwave, 4: order marker, 5: headlights, 6: building ground.

instance uniform vec4 colour : source_color = vec4(1.0);
instance uniform vec4 rival : source_color = vec4(1.0);
instance uniform float progress = 1.0;
instance uniform float style = 0.0;
instance uniform float strength = 1.0;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float w = fwidth(r) * 1.2;
	int s = int(style + 0.5);
	float a = 0.0;
	vec3 c = colour.rgb;
	if (s == 0) {
		a = smoothstep(0.80 - w, 0.80, r) * smoothstep(0.96 + w, 0.96, r) * 0.95 + smoothstep(1.0, 0.2, r) * 0.10;
	} else if (s == 1) {
		float ring = smoothstep(0.93 - w, 0.93, r) * smoothstep(0.985 + w, 0.985, r);
		float turn = atan(p.x, -p.y) / TAU + 0.5;
		c = mix(rival.rgb, colour.rgb, step(turn, progress));
		float haze = smoothstep(0.2, 0.95, r) * step(r, 0.95) * 0.13;
		float dash = step(0.3, fract(turn * 48.0 + TIME * 0.05)) * smoothstep(0.86 - w, 0.86, r) * smoothstep(0.885 + w, 0.885, r);
		a = ring * 0.95 + haze + dash * 0.35;
	} else if (s == 2) {
		float ring = smoothstep(0.92 - w, 0.92, r) * smoothstep(0.98 + w, 0.98, r);
		float cross_ = (smoothstep(0.012 + w, 0.012, abs(p.x)) + smoothstep(0.012 + w, 0.012, abs(p.y))) * step(r, 0.92) * step(0.72, r);
		float pulse = fract(TIME * 0.8);
		float wave = smoothstep(pulse - 0.10, pulse, r) * smoothstep(pulse + 0.01, pulse, r) * (1.0 - pulse);
		a = max(ring, cross_) + wave * 0.6 + step(r, 0.95) * 0.12;
	} else if (s == 3) {
		a = smoothstep(0.62, 0.92, r) * smoothstep(1.0, 0.94, r) * (1.0 - progress) * 0.7;
	} else if (s == 5) {
		float ahead = 1.0 - UV.y;
		float spread = 0.16 + 0.80 * ahead;
		float left = smoothstep(spread * 0.62, 0.0, abs(p.x + 0.12 + ahead * 0.10));
		float right = smoothstep(spread * 0.62, 0.0, abs(p.x - 0.12 - ahead * 0.10));
		a = (left + right) * smoothstep(0.0, 0.06, ahead) * pow(1.0 - ahead, 1.4) * 0.62;
	} else if (s == 6) {
		float ring = smoothstep(0.972 - w, 0.972, r) * smoothstep(0.998 + w, 0.998, r);
		float turn = atan(p.x, -p.y) / TAU + 0.5;
		float dash = step(0.35, fract(turn * 72.0 + TIME * 0.12));
		vec2 grid = abs(fract(p * 10.0) - 0.5);
		vec2 thin = fwidth(p * 10.0);
		float dots = smoothstep(0.075 + thin.x, 0.075, length(grid));
		a = ring * (0.35 + 0.65 * dash) + step(r, 0.972) * (0.04 + 0.10 * smoothstep(0.75, 0.97, r)) + dots * step(r, 0.96) * 0.30;
	} else {
		float k = 1.0 - progress;
		float ring = smoothstep(k * 0.8 - 0.12, k * 0.8 - 0.04, r) * smoothstep(k * 0.8 + 0.04, k * 0.8, r);
		a = ring + smoothstep(0.16, 0.12, r) * k;
	}
	ALBEDO = c * 1.25;
	ALPHA = clamp(a * strength, 0.0, 1.0);
}
