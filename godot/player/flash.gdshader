shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never;
// Muzzle flash. long 0: the star seen end on. long 1: the tongue seen from the side, muzzle at the left of the quad.
uniform float along = 0.0;
instance uniform float power = 0.0;
instance uniform float seed = 0.0;
float hash(float n) { return fract(sin(n * 91.345) * 47453.32); }
float noise(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); float n = i.x + i.y * 57.0; return mix(mix(hash(n), hash(n + 1.0), f.x), mix(hash(n + 57.0), hash(n + 58.0), f.x), f.y); }
void fragment() {
	float v;
	if (along < 0.5) {
		vec2 p = UV * 2.0 - 1.0; float r = length(p), a = atan(p.y, p.x);
		float ray = 0.42 + 0.30 * pow(abs(cos(a * 2.5 + seed)), 5.0) + 0.24 * (noise(vec2(a * 3.0 + 10.0, seed * 7.0)) - 0.5) + 0.12 * noise(vec2(a * 11.0 + 40.0, seed * 3.0));
		v = pow(clamp(1.0 - r / ray, 0.0, 1.0), 1.4) * (0.75 + 0.5 * noise(p * 6.0 + seed)) * 1.5;
		v += 0.35 * exp(-r * r * 9.0) * smoothstep(1.0, 0.6, r);
	} else {
		float x = UV.x, y = UV.y * 2.0 - 1.0;
		float w = 0.15 + 0.62 * sqrt(clamp(x, 0.0, 1.0)) * (1.0 - x) * 1.7;
		w *= 0.7 + 0.6 * noise(vec2(x * 5.0 - seed * 3.0, sign(y) * 3.0 + seed));
		v = pow(clamp(1.0 - abs(y) / max(w, 0.01), 0.0, 1.0), 1.2) * smoothstep(1.0, 0.25, x + 0.25 * noise(vec2(y * 5.0, seed * 9.0))) * 1.7;
		v *= 0.65 + 0.7 * noise(vec2(x * 9.0, y * 5.0 + seed * 5.0));
	}
	vec3 c = mix(vec3(1.0, 0.22, 0.03), vec3(1.0, 0.62, 0.18), smoothstep(0.05, 0.5, v)); c = mix(c, vec3(1.0, 0.93, 0.75), smoothstep(0.45, 1.0, v));
	ALBEDO = c * v * power * 4.5; ALPHA = 1.0;
}
