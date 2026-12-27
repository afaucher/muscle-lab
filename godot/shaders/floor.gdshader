shader_type spatial;
// Worn stone slabs.
varying vec3 w;
float h(vec2 p) { vec3 q = fract(vec3(p.xyx) * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
float n(vec2 x) { vec2 i = floor(x), f = fract(x); f = f * f * (3.0 - 2.0 * f); return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y); }
float f4(vec2 p) { return 0.5 * n(p) + 0.25 * n(p * 2.1 + 3.0) + 0.125 * n(p * 4.3 + 9.0) + 0.0625 * n(p * 8.7 + 1.0); }
float height(vec2 p, out float id) { p.x += step(1.0, mod(floor(p.y / 1.1), 2.0)) * 0.55; vec2 c = p / 1.1, i = floor(c), f = abs(fract(c) - 0.5); id = h(i); float e = 0.5 - max(f.x, f.y) + (f4(p * 9.0) - 0.45) * 0.025; return smoothstep(0.004, 0.022, e) * 0.012 + f4(p * 5.0) * 0.005 + id * 0.003; }
void vertex() { w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float id, q; float a = height(w.xz, id), e = 0.004; vec2 g = vec2(height(w.xz + vec2(e, 0), q) - a, height(w.xz + vec2(0, e), q) - a) / e;
	float fade = 1.0 - smoothstep(0.004, 0.02, length(fwidth(w.xz))); NORMAL = normalize((VIEW_MATRIX * vec4(normalize(vec3(-g.x * fade, 1.0, -g.y * fade)), 0.0)).xyz);
	float m = f4(w.xz * 2.3); ALBEDO = mix(vec3(0.045, 0.043, 0.045), vec3(0.12, 0.108, 0.098), m * 0.8 + id * 0.35) * smoothstep(-0.004, 0.012, a); ROUGHNESS = clamp(0.35 + 0.9 * m, 0.3, 1.0); SPECULAR = 0.35;
}
