shader_type spatial;
// A ward floor: worn vinyl squares in two greens, lifted at the seams, polished down the middle where everybody walked, with dirt along the walls and standing wet.
#include "dock.gdshaderinc"
uniform float half_wide = 5.5;
uniform float high = 3.4;
uniform vec4 panel[6];      // the lights in the ceiling: z, how bright, and half their size
// What the polish sees of the room above: the lights exactly where they hang, as blurred as the floor is dull. Things on screen come from screen space reflections.
vec3 mirror(vec3 from, vec3 dir, float rough) {
	float t = (high - 0.03) / max(dir.y, 0.02); vec2 p = from.xz + dir.xz * t; float side = (half_wide - sign(dir.x) * from.x) / max(abs(dir.x), 1e-4); vec3 c = side < t ? mix(vec3(0.010, 0.020, 0.017), vec3(0.030, 0.034, 0.030), smoothstep(1.2, 1.6, from.y + dir.y * side)) : vec3(0.020, 0.023, 0.021); if (side < t) return c;
	float w = 0.03 + rough * rough * t * 1.3; for (int i = 0; i < 6; i++) { vec2 a = abs(p - vec2(0.0, panel[i].x)); vec2 k = smoothstep(panel[i].zw + w, panel[i].zw - w, a); c += vec3(0.80, 0.95, 0.86) * panel[i].y * k.x * k.y * (panel[i].z * panel[i].w) / ((panel[i].z + w * 0.5) * (panel[i].w + w * 0.5)); }
	return c; }
float h1(vec2 p) { vec3 q = fract(vec3(p.xyx) * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
void vertex() { CARRY }
void fragment() {
	vec2 u = wp.xz; vec4 A = texture(tex, u * 0.083 + 0.2), B = texture(tex, u * 0.31), C = texture(tex, u * 1.6);
	float size = 0.45; vec2 cell = floor(u / size), rel = (fract(u / size) - 0.5) * size, f = abs(rel); float gap = size * 0.5 - max(f.x, f.y); float r = h1(cell + 11.0);
	float seam = 1.0 - smoothstep(0.001, 0.0045, gap + (C.r - 0.5) * 0.002); float odd = mod(cell.x + cell.y, 2.0);
	vec3 col = mix(vec3(0.235, 0.265, 0.225), vec3(0.115, 0.165, 0.145), odd) * (0.84 + 0.28 * r) * (0.82 + 0.3 * C.g); col = mix(col, col * 1.25, 0.25 * step(0.6, texture(tex, u * 7.0).g));
	float path = 1.0 - smoothstep(1.2, 2.6, abs(u.x + (A.r - 0.5) * 1.6)); col = mix(col, mix(col, vec3(0.20, 0.205, 0.18), 0.55), path * smoothstep(0.35, 0.65, B.r));
	// squares that have come up, and the black glue under them
	float gone = step(0.80 + 0.12 * r, A.r * 0.8 + B.r * 0.35); vec3 glue = mix(vec3(0.028, 0.026, 0.022), vec3(0.14, 0.13, 0.115), smoothstep(0.35, 0.7, C.r)); col = mix(col, glue, gone); col = mix(col, vec3(0.03, 0.028, 0.024), seam * 0.8);
	// wheels and heels
	float scuff = smoothstep(0.60, 0.68, texture(tex, vec2(u.x * 2.9, u.y * 0.16)).r) * smoothstep(0.42, 0.6, B.r); col *= 1.0 - 0.45 * scuff;
	float edge = smoothstep(1.3, 0.0, half_wide - abs(u.x) + (B.r - 0.5) * 1.1); float dirt = clamp(edge * 0.8 + smoothstep(0.52, 0.72, B.r * 0.7 + C.r * 0.3) * 0.5, 0.0, 1.0); col = mix(col, vec3(0.052, 0.045, 0.032) * (0.7 + 0.6 * C.r), dirt * 0.75);
	float wet = smoothstep(0.47, 0.57, A.r * 0.55 + B.r * 0.30 + 0.10 * path) * (1.0 - 0.6 * gone); col *= 1.0 - 0.42 * wet;
	float brown = smoothstep(0.70, 0.80, texture(tex, u * 0.19 + 0.63).r * 0.8 + C.r * 0.15 + B.r * 0.05); col = mix(col, vec3(0.060, 0.012, 0.007), brown * 0.75);      // old blood
	vec2 fw = fwidth(u); float seen = 1.0 - smoothstep(0.004, 0.018, max(fw.x, fw.y)); float e = 0.004; vec2 rise = vec2(texture(tex, (u + vec2(e, 0.0)) * 1.6).r - C.r, texture(tex, (u + vec2(0.0, e)) * 1.6).r - C.r) / e; vec2 wave = vec2(texture(tex, (u + vec2(0.03, 0.0)) * 0.31).r - B.r, texture(tex, (u + vec2(0.0, 0.03)) * 0.31).r - B.r) / 0.03;
	// each square lies a little off level, its edges curl where the glue has let go, the concrete beneath shows through as waves
	float curl = step(0.72, r) * (1.0 - gone); vec2 slope = ((vec2(h1(cell + 2.1), h1(cell + 6.4)) - 0.5) * 0.022 + sign(rel) * smoothstep(size * 0.5 - 0.05, size * 0.5, f) * 0.13 * curl - sign(rel) * smoothstep(size * 0.5 - 0.006, size * 0.5 - 0.001, f) * 0.25 * seen) * (1.0 - gone) + wave * 0.012 + rise * mix(0.0006, 0.0075, gone) * seen;
	float h = -seam * 0.0012 - gone * 0.0030 - scuff * 0.0003; NORMAL = mix(press(lean(NORMAL, TANGENT, BINORMAL, slope), VERTEX, h, 1.1), normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz), wet * 0.8);
	float rough = mix(mix(0.46 - 0.20 * path * (1.0 - scuff) + 0.18 * C.r, 0.92, max(gone, dirt * 0.8)), 0.05 + 0.06 * C.r, wet); vec3 back = normalize((INV_VIEW_MATRIX * vec4(reflect(-VIEW, NORMAL), 0.0)).xyz); back.y = abs(back.y); RADIANCE = vec4(mirror(wp, back, rough), 1.0);
	ALBEDO = col; ROUGHNESS = rough; SPECULAR = mix(0.5, 0.6, wet); AO = 1.0 - 0.5 * seam; AO_LIGHT_AFFECT = 0.3;
}
