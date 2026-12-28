shader_type spatial;
render_mode unshaded, blend_add, shadows_disabled, cull_disabled, depth_draw_never;

varying float age;
varying vec4 tint;

void vertex() {
	age = INSTANCE_CUSTOM.y;
	tint = COLOR;
	UV = VERTEX.xy;
}

void fragment() {
	float d = length(UV * vec2(1.0, 1.0));
	ALBEDO = tint.rgb * 2.4;
	ALPHA = smoothstep(1.0, 0.0, d) * (1.0 - age * age) * tint.a;
}
