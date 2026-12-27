shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, blend_premul_alpha, fog_disabled;
// One wisp of the smoke that leaks from a smoky eye. Drawn by GPU particles; `hot` is how bright the ember is.
instance uniform float hot = 0.3;
varying vec2 seed; varying float age;
float h2(vec2 p) { vec3 q = fract(vec3(p.xyx) * vec3(0.1031, 0.103, 0.0973)); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
float n2(vec2 p) { vec2 i = floor(p), f = p - i; f = f * f * (3.0 - 2.0 * f); return mix(mix(h2(i), h2(i + vec2(1, 0)), f.x), mix(h2(i + vec2(0, 1)), h2(i + vec2(1, 1)), f.x), f.y); }
void vertex() {
	float s = length(MODEL_MATRIX[0].xyz); float a = INSTANCE_CUSTOM.x; float c = cos(a), k = sin(a); // turn to the camera, keep mostly upright, taller than wide
	vec3 up = normalize(mix(vec3(0.0, 1.0, 0.0), INV_VIEW_MATRIX[1].xyz, 0.3)); vec3 z = INV_VIEW_MATRIX[2].xyz; vec3 r = normalize(cross(up, z)); up = normalize(cross(z, r));
	vec2 q = vec2(c * VERTEX.x - k * VERTEX.y, k * VERTEX.x + c * VERTEX.y); vec3 w = MODEL_MATRIX[3].xyz + (r * q.x * 0.75 + up * q.y * 1.35) * s + z * 0.012;   // a touch nearer the viewer, so it clears the brow
	 VERTEX = (inverse(MODEL_MATRIX) * vec4(w, 1.0)).xyz;
	seed = vec2(float(INSTANCE_ID) * 7.31, float(INSTANCE_ID) * 3.17); age = INSTANCE_CUSTOM.y;
}
void fragment() {
	vec2 p = UV * 2.0 - 1.0; float r = length(p); vec2 q = p * vec2(1.5, 0.9) + seed; q.y += age * 1.3; q.x += 0.5 * (n2(q * 1.3 + 4.0) - 0.5) * (1.0 + 2.0 * age);
	float n = 0.6 * n2(q * 1.7) + 0.4 * n2(q * 3.9 + 2.0); float wisp = 1.0 - smoothstep(0.02, 0.20 + 0.10 * age, abs(n - 0.5)); // thin curling sheets, not puffs
	float a = wisp * smoothstep(1.0, 0.15, r) * smoothstep(0.0, 0.12, age) * pow(1.0 - age, 0.85) * COLOR.a * 1.35; a = clamp(a, 0.0, 1.0);
	vec3 smoke = vec3(0.010, 0.009, 0.011); vec3 lit = vec3(0.55, 0.07, 0.01) * min(hot, 2.5) * pow(1.0 - age, 5.0) * 0.30;
	ALBEDO = (smoke + lit) * a; ALPHA = a * 0.95;
}
