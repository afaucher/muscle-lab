shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
instance uniform float show = 0.0;
instance uniform float seed = 0.0;
instance uniform float age = 0.0;
float hash(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5453); }
float noise(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + 1.0), f.x), f.y); }
void fragment() {
	vec2 p = UV * 2.0 - 1.0; vec2 q = p * 1.6 + seed * 17.0;
	q += 1.1 * vec2(noise(q * 1.3 + vec2(0.0, age * 1.4)), noise(q * 1.3 + 31.0 - age)) - 0.55;
	float n = noise(q * 1.8) * 0.55 + noise(q * 3.9) * 0.30 + noise(q * 8.1) * 0.15;
	float v = smoothstep(0.34 + 0.25 * age, 0.85, n + 0.25 * (1.0 - length(p))) * smoothstep(1.0, 0.25, length(p));
	ALBEDO = vec3(0.26, 0.275, 0.30); ALPHA = v * show * 0.34;
}
