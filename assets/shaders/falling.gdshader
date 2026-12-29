shader_type spatial;
render_mode unshaded, shadows_disabled, depth_draw_never, cull_disabled, blend_mix;
// Rain and snow in the air. The drops live in a box in front of the camera and wrap around at its sides, so that a
// few thousand of them fill any view without a line of simulation code.

global uniform vec4 sky_light : source_color;
global uniform vec4 air_light : source_color;

uniform bool flakes = false;
uniform float amount = 0.0; // Share of the drops that fall.
uniform float box = 100.0; // Side of the box in metres.
uniform vec3 middle = vec3(0.0);
uniform vec3 moved = vec3(0.0); // How far the box itself has moved and the drops have fallen, both in boxes.
uniform vec3 fallen = vec3(0.0);
uniform vec3 way = vec3(0.0, -1.0, 0.0); // Direction of the fall.
uniform float gust = 0.0;

varying float fade;

void vertex() {
	vec3 seed = INSTANCE_CUSTOM.xyz;
	vec3 place = fract(seed - moved + fallen * (0.85 + 0.3 * INSTANCE_CUSTOM.w));
	if (flakes) {
		float t = TIME * (0.8 + seed.x) + seed.y * 40.0;
		place += vec3(sin(t), 0.0, cos(t * 0.83)) * (0.012 + gust * 0.006);
	}
	vec3 at = middle + (place - 0.5) * box;
	vec3 eye = CAMERA_POSITION_WORLD - at;
	float gap = length(eye);
	// About the same size on the screen, whatever the zoom.
	float size = clamp(gap, box * 0.12, box * 1.5) * (flakes ? 0.0014 + 0.0026 * seed.z * seed.z : 0.00085);
	vec3 along = flakes ? INV_VIEW_MATRIX[1].xyz : way;
	vec3 side = normalize(cross(along, eye));
	vec3 up = flakes ? along * size : along * size * (22.0 + 26.0 * seed.z);
	VERTEX = at + side * VERTEX.x * size + up * VERTEX.y;
	vec3 edge = abs(place - 0.5) * 2.0;
	fade = smoothstep(1.0, 0.75, max(max(edge.x, edge.y), edge.z)) * smoothstep(0.03, 0.12, gap / box);
	if (fract(seed.x * 13.7 + seed.y * 5.1) >= amount) {
		VERTEX = vec3(0.0);
		fade = 0.0;
	}
	UV = UV * 2.0 - 1.0;
}

void fragment() {
	float shape = flakes ? smoothstep(1.0, 0.35, length(UV)) : (1.0 - UV.x * UV.x) * smoothstep(1.0, 0.2, abs(UV.y));
	ALBEDO = flakes ? vec3(0.86, 0.88, 0.95) * mix(air_light.rgb, vec3(1.0), 0.25) : mix(sky_light.rgb, vec3(0.62, 0.66, 0.80) * air_light.rgb, 0.7);
	ALPHA = shape * fade * (flakes ? 0.92 : 0.40);
}
