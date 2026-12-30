shader_type spatial;
render_mode unshaded, shadows_disabled, depth_prepass_alpha;
// Toy smoke: opaque round puffs with lobed edges that shrink away instead of fading, like the clustered trees.

global uniform vec4 air_light : source_color;

uniform bool fire = false;

varying float age;
varying float seed;
varying vec4 tint;

void vertex() {
	age = INSTANCE_CUSTOM.y;
	seed = float(INSTANCE_ID) * 1.618;
	tint = vec4(pow(COLOR.rgb, vec3(2.2)), COLOR.a);
	float scale = length(MODEL_MATRIX[0].xyz);
	float spin = seed + age * 0.7;
	mat4 face = mat4(INV_VIEW_MATRIX[0] * scale, INV_VIEW_MATRIX[1] * scale, INV_VIEW_MATRIX[2] * scale, MODEL_MATRIX[3]);
	vec2 v = VERTEX.xy;
	VERTEX.xy = v;
	UV = v;
	MODELVIEW_MATRIX = VIEW_MATRIX * face;
}

void fragment() {
	vec2 p = UV;
	float a = atan(p.y, p.x);
	float r = length(p);
	float lobes = 0.80 + 0.13 * sin(a * 3.0 + seed * 2.3) + 0.07 * sin(a * 5.0 - seed * 4.1);
	float edge = lobes * smoothstep(1.0, 0.72, age);
	if (r > edge) {
		discard;
	}
	float round_ = sqrt(max(1.0 - (r * r) / max(edge * edge, 1e-3), 0.0));
	float lit = clamp(dot(normalize(vec3(p, round_ + 0.15)), normalize(vec3(-0.45, 0.75, 0.5))), 0.0, 1.0);
	vec3 colour = tint.rgb;
	if (fire) {
		vec3 hot = vec3(2.6, 1.9, 0.9);
		vec3 warm = vec3(2.0, 0.72, 0.16);
		vec3 dark = vec3(0.052, 0.036, 0.062);  // The colour of the smoke that follows.
		float t = clamp(age * 1.55 + (1.0 - round_) * 0.22, 0.0, 1.0);
		colour = t < 0.35 ? mix(hot, warm, t / 0.35) : mix(warm, dark, smoothstep(0.35, 0.72, t));
		colour *= mix(mix(0.86, 0.55, t), mix(1.06, 1.25, t), lit);
	} else {
		colour *= mix(0.55, 1.18, lit) * air_light.rgb;
	}
	ALBEDO = colour;
	ALPHA = clamp((edge - r) * 9.0, 0.0, 1.0) * tint.a;
}
