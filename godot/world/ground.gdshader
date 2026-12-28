shader_type spatial;
// Worn, cracked concrete floor with standing water.
#include "dock.gdshaderinc"
uniform float wet : hint_range(0.0, 1.0) = 0.55;
void vertex() { CARRY }
float h1(vec2 p) { vec3 q = fract(vec3(p.xyx) * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
vec2 drops(vec2 p, float cell, float t) {   // rings from drips
	vec2 i = floor(p / cell); float r = h1(i + cell); float ph = t * (0.45 + 0.4 * r) + r * 9.0; vec2 c = (i + 0.5 + 0.28 * vec2(h1(i + 3.1 + floor(ph)) - 0.5, h1(i + 7.7 + floor(ph)) - 0.5)) * cell;
	float a = fract(ph); vec2 d = p - c; float l = length(d); float w = l - a * cell * 0.36; return d / max(l, 0.001) * sin(w * 150.0) * exp(-w * w * 2600.0) * (1.0 - a) * (1.0 - a); }
// What still water sees besides the things on screen (those come from screen space reflections): the lamps, exactly where they hang, the columns and the dim roof.
uniform vec4 lamp_at[9]; uniform vec4 lamp_dir[9]; uniform vec4 red_at[5]; uniform vec2 col_x = vec2(-3.0, 3.5); uniform float col_z[5]; uniform float col_half = 0.41;
vec3 mirror(vec3 ro, vec3 rd, float rough) {
	float up = max(rd.y, 0.001); float tr = min((3.8 - ro.y) / up, min((sign(rd.x) * 7.2 - ro.x) / (abs(rd.x) < 0.001 ? 0.001 * sign(rd.x + 0.0001) : rd.x), 40.0)); vec3 c = mix(vec3(0.020, 0.025, 0.028), vec3(0.055, 0.066, 0.073), exp(-up * 7.0)); float hit = 1e3;
	vec2 iv = 1.0 / (rd.xz + vec2(1e-5));
	for (int i = 0; i < 10; i++) { vec2 m = (vec2(col_x[i & 1], col_z[i / 2]) - ro.xz) * iv, k = abs(iv) * col_half; vec2 a = m - k, b = m + k; float n = max(a.x, a.y), f = min(b.x, b.y); if (n < f && n > 0.0 && n < tr && n < hit) { hit = n; c = vec3(0.050, 0.052, 0.052) * exp(-n * 0.05) + 0.02; } }
	for (int i = 0; i < 9; i++) {
		vec3 h = lamp_dir[i].xyz, w = ro - lamp_at[i].xyz; float b = dot(rd, h), cc = dot(h, h), d = dot(rd, w), s = clamp((dot(h, w) - b * d) / max(cc - b * b, 1e-4), -1.0, 1.0), t = b * s - d; if (t < 0.0 || t > hit) continue;
		float q = length(w + rd * t - h * s), wd = 0.045 + rough * rough * 1.1 * t; c += vec3(0.80, 0.93, 1.0) * 2.2 * lamp_at[i].w * (0.045 / wd) * exp(-q * q / (wd * wd)) * exp(-t * 0.03); }
	for (int i = 0; i < 5; i++) { vec3 w = ro - red_at[i].xyz; float t = -dot(rd, w); if (t < 0.0 || t > hit + 0.2) continue; float q = length(w + rd * t), wd = 0.07 + rough * rough * 1.1 * t; c += vec3(1.0, 0.07, 0.02) * 2.0 * red_at[i].w * (0.07 / wd) * exp(-q * q / (wd * wd)); }
	return c; }
void fragment() {
	vec2 u = wp.xz; vec4 A = texture(tex, u * 0.071 + 0.21), B = texture(tex, u * 0.29), C = texture(tex, u * 1.45);
	float e = 0.004; vec4 Cu = texture(tex, (u + vec2(e, 0.0)) * 1.45), Cv = texture(tex, (u + vec2(0.0, e)) * 1.45);
	// slabs
	vec2 j = abs(fract(u / vec2(3.4, 2.5) + vec2(0.42, 0.1)) - 0.5) * vec2(3.4, 2.5); float jd = min(abs(j.x), abs(j.y)) + (C.r - 0.5) * 0.022; float joint = (1.0 - smoothstep(0.004, 0.017, abs(jd))) * (0.35 + 0.5 * smoothstep(0.4, 0.6, B.r));
	float slab = h1(floor(u / vec2(3.4, 2.5) + vec2(0.92, 0.6)));
	float cr = texture(tex, u * 0.155 + 0.4).b; float crack = (1.0 - smoothstep(0.0, 0.045, cr)) * smoothstep(0.42, 0.58, A.g * 0.3 + B.r * 0.7); float low = max(crack, joint);
	float worn = smoothstep(0.60, 0.63, B.r * 0.7 + C.r * 0.35);   // skin gone, stones showing
	vec3 col = mix(vec3(0.050, 0.051, 0.050), vec3(0.130, 0.129, 0.122), smoothstep(0.2, 0.8, B.r * 0.55 + A.g * 0.15 + slab * 0.3)) * (0.7 + 0.5 * C.g);
	col = mix(col, mix(vec3(0.07), vec3(0.21, 0.20, 0.185), C.a) * (0.7 + 0.5 * C.g), worn * 0.7);
	// old markings
	float mark = 0.0; mark = max(mark, 1.0 - smoothstep(0.050, 0.055, abs(abs(u.x - 0.25) - 2.35))); mark *= step(-13.0, u.y) * step(u.y, 5.0);
	vec2 bx = u - vec2(-5.3, -5.75); float box = step(abs(bx.x), 1.45) * step(abs(bx.y), 1.1); mark = max(mark, box * band(bx.x + bx.y, 0.5, 0.42));
	float keep = mark * (1.0 - smoothstep(0.47, 0.55, B.r * 0.45 + C.r * 0.3 + A.r * 0.25)) * (1.0 - low); col = mix(col, vec3(0.46, 0.30, 0.05) * (0.5 + 0.6 * C.g), keep * 0.8);
	float oil = smoothstep(0.60, 0.72, texture(tex, u * 0.13 + 0.63).r + (C.r - 0.5) * 0.1); col = mix(col, col * vec3(0.28, 0.26, 0.25), oil * 0.85);
	// water: lies in the hollows
	float lv = A.r * 0.62 + B.r * 0.26 + C.r * 0.06 + (1.0 - cr) * 0.02 + low * 0.03 + (wet - 0.5) * 0.5 + 0.19 * exp(-dot((u - vec2(-0.7, 0.6)) * vec2(0.55, 0.45), (u - vec2(-0.7, 0.6)) * vec2(0.55, 0.45))) + 0.07 * exp(-dot((u - vec2(1.8, -5.0)) * 0.4, (u - vec2(1.8, -5.0)) * 0.4)); float damp = smoothstep(0.26, 0.47, lv); float water = smoothstep(0.495, 0.54, lv + (C.r - 0.5) * 0.03);
	col *= mix(1.0, 0.48, damp); col = mix(col, col * vec3(0.55, 0.58, 0.58), water); col *= 1.0 - 0.8 * low * (1.0 - 0.6 * water);
	float rough = mix(0.86, 0.27 + 0.20 * C.g, damp); rough = mix(rough, 0.24, oil * 0.6 * (1.0 - water)); rough = mix(rough, 0.035, water);
	float dry = 1.0 - water; float k = (0.0035 + 0.004 * worn) * dry; vec3 n = bump(NORMAL, TANGENT, BINORMAL, C.r * k + C.g * 0.0015 * dry + C.a * 0.002 * worn * dry, Cu.r * k + Cu.g * 0.0015 * dry + Cu.a * 0.002 * worn * dry, Cv.r * k + Cv.g * 0.0015 * dry + Cv.a * 0.002 * worn * dry, e, 1.0);
	n = press(n, VERTEX, (-0.007 * joint - 0.005 * crack - 0.005 * worn + 0.0012 * keep) * dry - 0.004 * water, 1.0);
	vec2 far = fwidth(u); float near = 1.0 - smoothstep(0.006, 0.03, max(far.x, far.y)); vec2 r = vec2(0.0);
	if (water > 0.01 && near > 0.0) r = (drops(u, 0.62, TIME) + drops(u + 0.31, 0.47, TIME * 1.1)) * 0.10 * near;
	r += (vec2(texture(tex, u * 0.5 + TIME * 0.006).r, texture(tex, u * 0.5 + 0.5 - TIME * 0.005).r) - 0.5) * 0.012;
	vec3 vn = normalize((VIEW_MATRIX * vec4(r.x, 0.0, r.y, 0.0)).xyz + n) ; NORMAL = normalize(mix(n, vn, water));
	vec3 wr = normalize((INV_VIEW_MATRIX * vec4(reflect(-VIEW, NORMAL), 0.0)).xyz); wr.y = abs(wr.y); RADIANCE = vec4(mirror(wp, wr, rough), 1.0);
	ALBEDO = col; ROUGHNESS = rough; SPECULAR = mix(0.4, 0.6, damp) + 0.4 * water; AO = 1.0 - 0.6 * low * dry; AO_LIGHT_AFFECT = 0.3;
}
