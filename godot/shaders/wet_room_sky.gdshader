shader_type sky;
// Optional surroundings for wet surfaces: a dark room with a few tall soft lamps. Wet film only looks wet when there is
// something bright and narrow to reflect. Use it as the Environment's reflection source (or build a ReflectionProbe
// scene with emissive strips); the visible background can stay whatever you like.
uniform vec3 room = vec3(0.012, 0.018, 0.02);
uniform vec3 lamp = vec3(1.0, 0.92, 0.80);
uniform float strength = 9.0;
float strip(vec3 d, float turn, float half_width, float low, float high) {
	float a = atan(d.x, d.z) - turn; a = abs(mod(a + PI, TAU) - PI);
	return (1.0 - smoothstep(half_width * 0.6, half_width, a)) * smoothstep(low - 0.08, low, d.y) * (1.0 - smoothstep(high, high + 0.08, d.y));
}
void sky() {
	vec3 d = EYEDIR;
	float k = strip(d, 0.62, 0.05, 0.05, 0.85) * 1.5 + strip(d, -0.75, 0.04, 0.05, 0.8) + strip(d, 2.7, 0.045, 0.05, 0.85) * 1.2 + strip(d, -2.6, 0.04, 0.05, 0.8);
	COLOR = room + lamp * strength * k + vec3(0.35, 0.6, 0.7) * strength * 0.3 * (strip(d, 1.6, 0.05, -0.2, 0.7) + strip(d, -1.7, 0.05, -0.2, 0.7));
}
