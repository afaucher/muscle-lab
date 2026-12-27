shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// The brain, seen through a hole in the skull. COLOR r = crevice shading, g = cortex 0, cerebellum 0.5, brainstem 1.
uniform vec4 craters[24];     // where it has been shot through: middle and radius, in rest space, in the order they came
uniform vec3 paths[24];       // which way that shot was going
uniform int count = 0;
uniform vec4 holes[8];        // the holes in the skull: only under them does light get in
uniform vec3 inward[8];
uniform float ruin : hint_range(0.0, 1.0) = 0.0;   // 0 whole .. 1 pulp
varying vec3 r; varying vec3 at; varying vec2 c; varying float torn; varying mat3 turn;
float h3(vec3 p) { p = fract(p * 0.1031); p += dot(p, p.zyx + 31.32); return fract((p.x + p.y) * p.z); }
float vn(vec3 x) { vec3 i = floor(x), f = x - i; f = f * f * (3.0 - 2.0 * f); return mix(mix(mix(h3(i), h3(i + vec3(1, 0, 0)), f.x), mix(h3(i + vec3(0, 1, 0)), h3(i + vec3(1, 1, 0)), f.x), f.y), mix(mix(h3(i + vec3(0, 0, 1)), h3(i + vec3(1, 0, 1)), f.x), mix(h3(i + vec3(0, 1, 1)), h3(i + vec3(1, 1, 1)), f.x), f.y), f.z); }
float fbm(vec3 p) { return 0.55 * vn(p) + 0.28 * vn(p * 2.03 + 7.0) + 0.17 * vn(p * 4.1 + 3.0); }
void vertex() {
	r = VERTEX; c = COLOR.rg; vec3 p = VERTEX, n = NORMAL; torn = 0.0;
	for (int i = 0; i < count; i++) {   // push whatever is inside the ball out of its far side, along the shot: a hole with a floor
		vec3 q = p - craters[i].xyz; float R = craters[i].w * (0.80 + 0.45 * vn(r * 150.0 + float(i))); float d = length(q);
		if (d < R) { float b = dot(q, paths[i]); float go = -b + sqrt(max(b * b - d * d + R * R, 0.0)); p += paths[i] * go; n = normalize(craters[i].xyz - p); torn = 1.0; }
		else { torn = max(torn, 1.0 - smoothstep(1.0, 1.7, d / R)); }
	}
	float lump = fbm(r * 70.0) - 0.5; p += ruin * (vec3(0.0, -0.010 - 0.012 * smoothstep(1.60, 1.70, r.y), 0.0) + n * lump * 0.012);   // what is left slumps
	VERTEX = p; NORMAL = n; at = p; turn = MODELVIEW_NORMAL_MATRIX;
}
void fragment() {
	vec3 n = normalize(NORMAL); float near = 1.0 - smoothstep(0.0004, 0.0014, length(fwidth(at))); float open = smoothstep(0.12, 0.85, c.r); float t = clamp(max(torn, ruin * 0.75) + (fbm(at * 260.0) - 0.5) * 0.7 * step(0.01, torn + ruin), 0.0, 1.0);
	float big = fbm(r * 90.0); vec3 alb = mix(vec3(0.19, 0.050, 0.048), vec3(0.33, 0.145, 0.120), big); if (c.g > 0.25) { alb = mix(alb, vec3(0.40, 0.17, 0.13), 0.6) * (0.75 + 0.5 * vn(vec3(r.x * 60.0, r.y * 900.0, r.z * 60.0))); }
	float v1 = abs(fbm(r * vec3(85.0, 85.0, 85.0) + 5.0) - 0.47); float v2 = abs(fbm(r * 190.0 + 15.0) - 0.47); float ves = max(1.0 - smoothstep(0.006, 0.020, v1), 0.7 * (1.0 - smoothstep(0.008, 0.024, v2))); alb = mix(alb, vec3(0.15, 0.006, 0.012), ves * 0.8);   // vessels
	alb = mix(vec3(0.075, 0.003, 0.004), alb, smoothstep(0.0, 0.8, open)); alb = mix(alb, vec3(0.13, 0.004, 0.004), smoothstep(0.50, 0.64, fbm(r * 55.0 + 31.0)) * 0.85);   // blood lies in the furrows and in sheets over the top
	vec3 pulp = mix(vec3(0.10, 0.003, 0.003), vec3(0.36, 0.13, 0.10), smoothstep(0.46, 0.72, fbm(at * 420.0))); pulp = mix(pulp, vec3(0.055, 0.002, 0.003), smoothstep(0.5, 0.65, fbm(at * 110.0 + 3.0))); alb = mix(alb, pulp, t);
	float lit = 0.0; for (int i = 0; i < 8; i++) { if (holes[i].w > 0.0) { vec3 f = at - holes[i].xyz; float deep = dot(f, inward[i]); lit = max(lit, (1.0 - smoothstep(0.45, 1.15, length(f - inward[i] * deep) / holes[i].w)) * (1.0 - smoothstep(0.012, 0.045, deep) * 0.8)); } } alb *= mix(vec3(0.07, 0.03, 0.03), vec3(1.0), lit);
	float h_e = 0.0003; vec3 k = vec3(mix(240.0, 520.0, t)); float h0 = fbm(at * k); vec3 g = vec3(fbm((at + vec3(h_e, 0, 0)) * k) - h0, fbm((at + vec3(0, h_e, 0)) * k) - h0, fbm((at + vec3(0, 0, h_e)) * k) - h0) / h_e * mix(0.00012, 0.0007, t) * near; g = turn * g; n = normalize(n - (g - dot(g, n) * n));
	ALBEDO = alb; NORMAL = n; ROUGHNESS = mix(0.16, 0.24, t); SPECULAR = 0.6 * mix(0.35, 1.0, open) * mix(0.15, 1.0, lit); AO = mix(0.35, 1.0, open); AO_LIGHT_AFFECT = 0.5; BACKLIGHT = vec3(0.35, 0.09, 0.06) * open; EMISSION = alb * vec3(1.0, 0.75, 0.7) * 0.035 * open;   // a little light finds its way in
}
