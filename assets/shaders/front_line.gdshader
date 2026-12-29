shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
// UV.x runs along the front in map units, UV.y across it: 0 on the NATO side, 1 on the Russian side.

uniform vec3 nato : source_color;
uniform vec3 russia : source_color;
uniform float shown = 1.0;

void fragment() {
	float across = UV.y * 2.0 - 1.0;
	float far = abs(across);
	vec3 side = across < 0.0 ? nato : russia;
	float pace = across < 0.0 ? UV.x : UV.x + 3.4;
	float tooth = abs(fract(pace / 6.8) - 0.5) * 2.0;
	float w = fwidth(far) * 1.2;
	float teeth = smoothstep(w, -w, far - 0.10 - max(tooth - 0.42, 0.0) * 1.05);
	float core = smoothstep(0.11 + w, 0.11 - w, far);
	float halo = pow(1.0 - far, 2.0) * 0.45;
	float pulse = 0.85 + 0.30 * sin(UV.x * 0.22 - TIME * 2.2) * sin(UV.x * 0.07 + TIME * 0.9);
	vec3 colour = mix(side * 1.5, vec3(1.9, 1.55, 1.15), core * 0.88);
	ALBEDO = colour * pulse;
	ALPHA = clamp(max(max(core, teeth * 0.92), halo), 0.0, 1.0) * shown;
}
