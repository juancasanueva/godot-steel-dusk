shader_type particles;
// Motion for particles that are emitted one by one from Fx. Position, size, velocity and colour come from the emitter call.

uniform vec3 gravity = vec3(0.0);
uniform float damping = 0.0;
uniform vec3 sizes = vec3(1.0);  // Size at birth, half way and at the end.
uniform bool streak = false;
uniform float spread = 0.45;  // How much lifetimes differ.

float random(uint n) {
	n = (n << 13U) ^ n;
	n = n * (n * n * 15731U + 789221U) + 1376312589U;
	return float(n & 0x7fffffffU) / float(0x7fffffff);
}

void start() {
	CUSTOM = vec4(0.0, 0.0, 0.0, 1.0 - spread * random(NUMBER + RANDOM_SEED));
	USERDATA1.x = length(TRANSFORM[0].xyz);
}

void process() {
	CUSTOM.y += DELTA / (LIFETIME * CUSTOM.w);
	if (CUSTOM.y >= 1.0) {
		ACTIVE = false;
	}
	VELOCITY += gravity * DELTA;
	float pace = length(VELOCITY);
	VELOCITY *= pace > 0.0001 ? max(pace - damping * DELTA * (1.0 + pace * 0.12), 0.0) / pace : 0.0;
	float t = clamp(CUSTOM.y, 0.0, 1.0);
	float size = USERDATA1.x * (t < 0.5 ? mix(sizes.x, sizes.y, t * 2.0) : mix(sizes.y, sizes.z, t * 2.0 - 1.0));
	mat3 turn = mat3(1.0);
	if (streak && pace > 0.0001) {
		vec3 up = VELOCITY / max(length(VELOCITY), 0.0001);
		vec3 side = normalize(cross(up, abs(up.y) < 0.95 ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0)));
		turn = mat3(side, up, cross(side, up));
	}
	TRANSFORM[0].xyz = turn[0] * size;
	TRANSFORM[1].xyz = turn[1] * size;
	TRANSFORM[2].xyz = turn[2] * size;
}
