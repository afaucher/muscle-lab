shader_type spatial;
// Old cast concrete: board marks, stains, cracks, broken edges. kind 1 = column (paint below, hazard corners), 2 = painted wall, 3 = ceiling and beams, 4 = rubble, 5 = barrier
#include "dock.gdshaderinc"
uniform vec3 paint : source_color = vec3(0.21, 0.30, 0.36);
uniform float paint_top = 1.42;
void vertex() { CARRY }
void fragment() {
	vec2 uv = face_uv(UV);
	vec2 u = uv + vec2(seed * 7.3, 0.0); bool rock = kind > 3.5 && kind < 4.5;
	vec4 A = texture(tex, u * 0.105 + seed), B = texture(tex, u * 0.43 + 0.3), C = texture(tex, u * 1.7);
	float e = 0.004; vec4 Cu = texture(tex, (u + vec2(e, 0.0)) * 1.7), Cv = texture(tex, (u + vec2(0.0, e)) * 1.7);
	float Bu = texture(tex, (u + vec2(0.012, 0.0)) * 0.43 + 0.3).r, Bv = texture(tex, (u + vec2(0.0, 0.012)) * 0.43 + 0.3).r;
	float ed = edge_dist(); float top = 4.2 - wp.y;
	// where the surface has broken away: along the edges, and in a few big patches
	float chip = 1.0 - smoothstep(0.0, 0.012, ed - 0.10 * max(0.0, B.r + C.r * 0.5 - 0.72) - 0.004);
	float sp = A.r * 0.75 + B.r * 0.35 + C.r * 0.12; float spall = smoothstep(0.845, 0.865, sp); float rim = spall * (1.0 - smoothstep(0.86, 0.90, sp));
	float gone = max(chip, spall);
	vec3 col = mix(vec3(0.085, 0.090, 0.090), vec3(0.235, 0.240, 0.235), smoothstep(0.25, 0.75, A.r * 0.5 + B.r * 0.5)) * (0.72 + 0.5 * C.g) * (0.85 + 0.3 * C.r);
	// marks of the boards it was cast in, and the holes of the ties
	float side = 1.0 - abs(normalize(wn).y); float board = band(uv.y + (B.r - 0.5) * 0.012, 0.6, 0.022) * side; col *= 1.0 - 0.42 * board * smoothstep(0.35, 0.55, A.g + B.r * 0.5 - 0.1);
	vec2 th = abs(fract(vec2(uv.x / 0.9, uv.y / 1.2 + 0.25)) - 0.5) * vec2(0.9, 1.2); float tie = (1.0 - smoothstep(0.014, 0.02, length(th))) * side; col *= 1.0 - 0.75 * tie;
	// cracks
	float cr = texture(tex, u * 0.19 + 0.17).b; float crack = (1.0 - smoothstep(0.0, 0.05, cr)) * smoothstep(0.46, 0.6, A.r) * (1.0 - gone);
	col *= 1.0 - 0.8 * crack;
	// water that has run down for years, and dirt in the corners
	float run = texture(tex, vec2(u.x * 0.8, u.y * 0.045 + seed)).r * 0.7 + texture(tex, vec2(u.x * 3.1, u.y * 0.08)).r * 0.3; float streak = smoothstep(0.50, 0.70, run) * side;
	col = mix(col, col * vec3(0.30, 0.32, 0.31), streak * (0.35 + 0.65 * smoothstep(2.6, 0.2, top))); float lime = smoothstep(0.70, 0.78, run + 0.08 * C.r) * side; col = mix(col, vec3(0.42, 0.42, 0.38), lime * 0.35);
	float rough = 0.88 - 0.38 * streak; float deep = -0.018 * smoothstep(0.845, 0.92, sp) - 0.005 * crack - 0.014 * tie - 0.0035 * board * smoothstep(0.35, 0.55, A.g + B.r * 0.5 - 0.1);
	// paint, rubbed and flaked off
	if (kind > 0.5 && kind < 2.5) {
		float line = paint_top + (B.r - 0.5) * 0.05; float on = (1.0 - smoothstep(line, line + 0.012, wp.y)) * side;
		float wear = A.r * 0.35 + B.r * 0.45 + C.r * 0.35 + 0.22 * smoothstep(0.55, 0.0, wp.y) + 0.10 * smoothstep(0.12, 0.0, ed) + 0.12 * streak; float keep = (1.0 - smoothstep(0.66, 0.69, wear)) * on * (1.0 - gone);
		vec3 pc = paint * (0.55 + 0.6 * B.r) * (0.75 + 0.45 * C.g); pc = mix(pc, pc * 0.35, streak * 0.6); deep += 0.0016 * keep; col = mix(col, pc, keep * 0.94); rough = mix(rough, 0.55 - 0.15 * streak, keep);
		float lip = on * smoothstep(0.64, 0.665, wear) * (1.0 - smoothstep(0.69, 0.72, wear)); col *= 1.0 - 0.35 * lip;
	}
	if ((kind > 0.5 && kind < 1.5) || kind > 4.5) {   // yellow and black on the corners
		vec3 an = abs(normalize(wn)); float along = an.x > an.z ? lp.z : lp.x; float half_w = an.x > an.z ? hs.z : hs.x; float d = half_w - abs(along);
		float zone = kind > 4.5 ? step(abs(wp.y - 0.56), 0.13) : (1.0 - smoothstep(0.115, 0.118, d)) * step(0.06, wp.y) * step(wp.y, 1.62); zone *= side;
		float st = band((kind > 4.5 ? along : d) + wp.y, 0.26, 0.5); float wear = B.r * 0.4 + C.r * 0.45 + 0.25 * smoothstep(0.5, 0.0, wp.y) + 0.12 * smoothstep(0.03, 0.0, ed); float keep = zone * (1.0 - smoothstep(0.60, 0.64, wear)) * (1.0 - chip);
		vec3 y = mix(vec3(0.025, 0.025, 0.027), vec3(0.62, 0.38, 0.035), st) * (0.6 + 0.6 * B.r) * (0.8 + 0.3 * C.g); y = mix(y, y * 0.3, streak * 0.5); col = mix(col, y, keep); rough = mix(rough, 0.5, keep);
	}
	// inside a break: coarse stone, and rust from the bars
	vec3 inner = mix(vec3(0.075, 0.075, 0.072), vec3(0.25, 0.245, 0.23), C.a) * (0.6 + 0.7 * C.g); float bar = (1.0 - smoothstep(0.012, 0.016, abs(fract(uv.x / 0.17) - 0.5) * 0.17)) * side * spall * step(0.90, sp) * step(kind, 3.5); inner = mix(inner, vec3(0.17, 0.065, 0.03) * (0.5 + C.g), bar);
	inner = mix(inner, vec3(0.15, 0.095, 0.06), spall * 0.25 * B.g); col = mix(col, inner, gone * (rock ? 0.4 : 1.0)); col *= 1.0 - 0.35 * rim; rough = mix(rough, 0.95, gone);
	float grime = smoothstep(0.55, 0.0, wp.y + (B.r - 0.5) * 0.5) * (rock ? 0.3 : 0.65) + smoothstep(0.7, 0.0, top) * 0.45 * side; col *= 1.0 - grime; rough = mix(rough, 0.35, smoothstep(0.35, 0.0, wp.y) * 0.7);
	float k = 0.0035 + 0.007 * gone; float h = C.r * k + C.g * 0.0012 + C.a * 0.003 * gone, hu = Cu.r * k + Cu.g * 0.0012 + Cu.a * 0.003 * gone, hv = Cv.r * k + Cv.g * 0.0012 + Cv.a * 0.003 * gone;
	vec3 n = bump(NORMAL, TANGENT, BINORMAL, h, hu, hv, e, 1.0); n = bump(n, TANGENT, BINORMAL, B.r, Bu, Bv, 0.012, 0.022); NORMAL = press(n, VERTEX, deep * smoothstep(0.012, 0.035, ed), 1.3);
	ALBEDO = col; ROUGHNESS = rough; SPECULAR = 0.35; AO = 1.0 - 0.7 * max(crack, max(tie, rim * 0.6)); AO_LIGHT_AFFECT = 0.4;
}
