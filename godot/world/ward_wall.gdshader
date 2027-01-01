shader_type spatial;
// Every tile sits a little askew with rounded edges, so a lamp breaks up over the wall the way it does on real glaze.
// Hospital walls: small tiles, green to shoulder height and cream above, cracked, stained and fallen off in patches. kind 3 = ceiling of square panels, kind 6 = painted plaster
#include "dock.gdshaderinc"
uniform float dado = 1.35;
uniform vec3 low_tile : source_color = vec3(0.25, 0.42, 0.36);
uniform vec3 high_tile : source_color = vec3(0.66, 0.67, 0.60);
float h1(vec2 p) { vec3 q = fract(vec3(p.xyx) * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
void vertex() { CARRY }
void fragment() {
	vec2 uv = face_uv(UV); vec4 A = texture(tex, uv * 0.11 + seed), B = texture(tex, uv * 0.47 + 0.3), C = texture(tex, uv * 1.9);
	bool ceil_ = kind > 2.5 && kind < 3.5, plain = kind > 5.5; float side = 1.0 - abs(normalize(wn).y);
	float size = ceil_ ? 0.6 : 0.15; vec2 cell = floor(uv / size), rel = (fract(uv / size) - 0.5) * size, f = abs(rel); float gap = size * 0.5 - max(f.x, f.y); float r = h1(cell + 3.7);
	float grout = plain ? 0.0 : 1.0 - smoothstep(ceil_ ? 0.006 : 0.0016, ceil_ ? 0.010 : 0.0034, gap);
	float run = texture(tex, vec2(uv.x * 0.9, uv.y * 0.05 + seed)).r * 0.65 + texture(tex, vec2(uv.x * 3.7, uv.y * 0.09)).r * 0.35;
	vec3 col; float rough; float h = 0.0; vec2 fw = fwidth(uv); float seen = 1.0 - smoothstep(0.004, 0.018, max(fw.x, fw.y));
	float e = 0.004; vec4 Cu = texture(tex, (uv + vec2(e, 0.0)) * 1.9), Cv = texture(tex, (uv + vec2(0.0, e)) * 1.9); vec2 grain_ = vec2(Cu.r - C.r, Cv.r - C.r) / e;      // how the clouds rise
	vec2 tilt = vec2(h1(cell + 1.3), h1(cell + 8.9)) - 0.5; vec2 slope;
	if (ceil_) {
		col = vec3(0.40, 0.395, 0.36) * (0.85 + 0.25 * r); float wet = smoothstep(0.50, 0.66, A.r * 0.7 + B.r * 0.4); float ring = smoothstep(0.46, 0.50, A.r * 0.7 + B.r * 0.4) * (1.0 - smoothstep(0.50, 0.56, A.r * 0.7 + B.r * 0.4));
		col = mix(col, vec3(0.20, 0.145, 0.075), wet * 0.55 + ring * 0.4); col *= 1.0 - 0.35 * step(0.62, C.a) * (1.0 - grout); col = mix(col, vec3(0.24, 0.24, 0.23), grout); rough = 0.95;
		float pit = smoothstep(0.50, 0.70, C.a); col *= 1.0 - 0.25 * pit; vec4 P = texture(tex, uv * 5.3); vec2 pits = vec2(texture(tex, (uv + vec2(0.0015, 0.0)) * 5.3).a - P.a, texture(tex, (uv + vec2(0.0, 0.0015)) * 5.3).a - P.a) / 0.0015;
		float rail = 1.0 - smoothstep(0.009, 0.011, gap); col = mix(col, vec3(0.33, 0.33, 0.30) * (0.55 + 0.6 * B.r), rail); rough = mix(rough, 0.5, rail); h = rail * 0.004;
		slope = (tilt * 0.035 + rel * (0.03 + 0.16 * wet * r) + pits * 0.0022 * seen + grain_ * 0.0012 * seen) * (1.0 - rail); col *= 1.0 - 0.45 * (1.0 - rail) * smoothstep(0.035, 0.010, gap);      // panels that have drunk water hang through
	} else {
		float y = wp.y; float below = plain ? 0.0 : 1.0 - step(dado, (cell.y + 0.5) * size); float strip = plain ? 0.0 : step(abs((cell.y + 0.5) * size - dado - size * 0.5), size * 0.5);
		col = plain ? vec3(0.44, 0.46, 0.41) : mix(high_tile, low_tile, below); col = mix(col, vec3(0.045, 0.06, 0.055), strip); col *= 0.86 + 0.22 * r; col *= 0.86 + 0.22 * C.g; rough = plain ? 0.75 : 0.22 + 0.25 * B.r;
		// crazing and cracks that run across the tiles
		float cr = texture(tex, uv * 0.23 + 0.17).b; float crack = (1.0 - smoothstep(0.0, 0.045, cr)) * smoothstep(0.45, 0.6, A.r); col *= 1.0 - 0.75 * crack;
		// tiles gone: whole ones, near where the wall is bad
		float bad = A.r * 0.75 + B.r * 0.30; float gone = plain ? smoothstep(0.66, 0.68, bad) : step(0.655 + 0.22 * r, bad); vec3 bed = mix(vec3(0.15, 0.145, 0.13), vec3(0.31, 0.295, 0.26), C.r) * (0.7 + 0.5 * C.g);
		col = mix(col, vec3(0.17, 0.165, 0.14) * (0.6 + 0.6 * B.r), grout * 0.9); col = mix(col, bed, gone); rough = mix(rough, 0.95, max(gone, grout * 0.8)); h = -gone * 0.008 - grout * 0.0012 - crack * 0.0012;
		vec2 round_ = sign(rel) * smoothstep(size * 0.5 - 0.0075, size * 0.5 - 0.002, f) * -0.42 * (1.0 - grout); float glazed = plain ? 0.0 : 1.0 - gone;
		slope = (tilt * 0.030 + round_ * seen + vec2(B.r - texture(tex, (uv + vec2(0.02, 0.0)) * 0.47 + 0.3).r, B.r - texture(tex, (uv + vec2(0.0, 0.02)) * 0.47 + 0.3).r) * 0.25) * glazed + grain_ * mix(plain ? 0.0016 : 0.0004, 0.0075, gone) * seen;
		float film = smoothstep(0.35, 0.75, C.r * 0.5 + B.r * 0.5); rough = mix(rough, rough + 0.28, film * glazed); col *= 1.0 - 0.35 * glazed * smoothstep(0.010, 0.002, gap) * (0.4 + B.r);      // dirt sits at the edges of each tile
		// what ran down it, the hands and trolleys that rubbed it, the damp at the bottom
		float streak = smoothstep(0.56, 0.78, run) * side; col = mix(col, col * vec3(0.46, 0.37, 0.24), streak * (0.45 + 0.5 * smoothstep(0.6, 3.2, y))); rough = mix(rough, 0.6, streak * 0.5);
		float damp = smoothstep(0.75, 0.0, y + (B.r - 0.5) * 0.7); col = mix(col, col * vec3(0.26, 0.25, 0.19), damp * 0.85); float rub = smoothstep(0.16, 0.0, abs(y - 0.95)) * smoothstep(0.45, 0.65, texture(tex, vec2(uv.x * 0.35, 0.3)).r); col *= 1.0 - 0.4 * rub;
		float mould = smoothstep(0.72, 0.90, A.g * 0.3 + B.r * 0.75 + 0.18 * smoothstep(2.4, 3.3, y)); col = mix(col, vec3(0.035, 0.042, 0.030), mould * 0.65);
	}
	NORMAL = press(lean(NORMAL, TANGENT, BINORMAL, slope), VERTEX, h, 1.2); ALBEDO = col; ROUGHNESS = rough; SPECULAR = ceil_ ? 0.25 : 0.5; AO = 1.0 - 0.4 * grout; AO_LIGHT_AFFECT = 0.3;
}
