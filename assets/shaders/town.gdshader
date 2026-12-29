shader_type spatial;
render_mode diffuse_lambert_wrap, specular_disabled;
// Little blocks with lit windows that stand for the bigger towns.

#include "dusk.gdshaderinc"

varying vec3 local;
varying vec3 size;
varying flat float seed;

void vertex() {
	size = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	local = VERTEX * size + vec3(0.0, size.y * 0.5, 0.0);
	seed = INSTANCE_CUSTOM.r;
}

void fragment() {
	vec3 face = abs((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec3 colour = mix(vec3(0.115, 0.085, 0.135), vec3(0.175, 0.085, 0.080), step(0.62, seed));
	vec3 glow = vec3(0.0);
	if (face.y < 0.5) {
		vec2 cell = vec2(local.x + local.z, local.y) / vec2(0.34, 0.42);
		float lit = step(0.52, hash21(floor(cell) + seed * 91.0));
		vec2 q = abs(fract(cell) - 0.5);
		float pane = step(q.x, 0.30) * step(q.y, 0.30);
		float sharp = 1.0 - smoothstep(0.5, 1.4, max(fwidth(cell.x), fwidth(cell.y)));
		glow = vec3(1.0, 0.70, 0.36) * mix(0.17, pane * lit, sharp) * 1.5;
		colour *= mix(1.0, 0.45, pane * sharp);
	} else {
		colour *= 1.15;
	}
	ALBEDO = colour;
	EMISSION = glow + LAMP_COLOUR * (exp(-local.y * 1.4 - 0.7) * 0.30 + 0.035);
	ROUGHNESS = 1.0;
}
