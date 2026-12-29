shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
// UV.x runs from the start to the tip in map units, UV.y across the shaft.

uniform vec3 colour : source_color = vec3(1.0, 0.72, 0.34);
uniform float reach = 40.0;
uniform float shown = 1.0;

void fragment() {
	float across = abs(UV.y * 2.0 - 1.0);
	float chevron = fract((UV.x + across * 2.4 - TIME * 9.0) / 5.0);
	float stripe = smoothstep(0.0, 0.10, chevron) * smoothstep(0.62, 0.52, chevron);
	float edge = smoothstep(0.80, 0.90, across);
	float born = smoothstep(0.0, reach * 0.45, UV.x);
	ALBEDO = colour * (1.05 + stripe * 0.7 + edge * 0.6);
	ALPHA = born * shown * mix(0.42, 0.95, max(stripe, edge));
}
