shader_type spatial;
// What a shot leaves on a wall, floor or crate. One flat square each, all drawn here: 0 stone, 1 wood, 2 metal, 3 blood, 4 scorch, 5 pool of blood, 6 blood dragged along the floor (along the square).
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
instance uniform float kind = 0.0; instance uniform float seed = 0.0; instance uniform float age = 0.0;
float h(vec2 p) { p = fract(p * vec2(123.34, 456.21) + seed); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float n(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y); }
float f3(vec2 p) { return 0.55 * n(p) + 0.3 * n(p * 2.1 + 3.0) + 0.15 * n(p * 4.3 + 9.0); }
void fragment() {
	vec2 p = UV * 2.0 - 1.0; float r = length(p), a = atan(p.y, p.x); vec3 col = vec3(0.0); float al = 0.0; ROUGHNESS = 0.9;
	float jag = f3(vec2(cos(a), sin(a)) * 2.6 + seed * 9.0);
	if (kind < 0.5) { float hole = smoothstep(0.17, 0.10, r + (jag - 0.5) * 0.10), chip = smoothstep(0.62, 0.42, r + (jag - 0.5) * 0.75); float ray = 0.0; for (int i = 0; i < 5; i++) { float q = float(i); float d = abs(sin(a - 6.283 * h(vec2(q, 2.0)))) * r + (n(p * 7.0 + q) - 0.5) * 0.05; if (cos(a - 6.283 * h(vec2(q, 2.0))) > 0.0) { ray = max(ray, smoothstep(0.022, 0.004, d) * smoothstep(0.5 + 0.5 * h(vec2(q, 5.0)), 0.2, r)); } }
		col = mix(vec3(0.34, 0.33, 0.31) * (0.6 + 0.7 * f3(p * 9.0)), vec3(0.015), max(hole, ray * 0.85)); al = max(max(chip * 0.92, hole), ray * 0.8); }
	else if (kind < 1.5) { vec2 g = p * vec2(1.0, 0.42); float q = length(g) + (n(vec2(p.x * 14.0, p.y * 2.0)) - 0.5) * 0.24; float hole = smoothstep(0.16, 0.08, r); float sp = smoothstep(0.34, 0.24, q); col = mix(vec3(0.42, 0.27, 0.14) * (0.6 + 0.8 * n(vec2(p.x * 22.0, p.y * 3.0))), vec3(0.012, 0.008, 0.005), hole); al = max(sp, hole); }
	else if (kind < 2.5) { float hole = smoothstep(0.16, 0.12, r), dent = smoothstep(0.34, 0.2, r); col = mix(vec3(0.55, 0.55, 0.56), vec3(0.01), hole); al = max(dent * 0.85, hole); METALLIC = 0.8 * (1.0 - hole); ROUGHNESS = 0.35; NORMAL_MAP_DEPTH = 1.0; }
	else if (kind < 3.5) { float s = 0.0; for (int i = 0; i < 9; i++) { float q = float(i); vec2 c = (vec2(h(vec2(q, 1.0)), h(vec2(q, 7.0))) - 0.5) * 1.3; float big = 0.05 + 0.13 * h(vec2(q, 4.0)); s = max(s, smoothstep(big, big * 0.7, length(p - c) + (n(p * 12.0) - 0.5) * 0.06)); vec2 u = normalize(c + 1e-4); vec2 l = p - c; float al2 = dot(l, u); if (al2 > 0.0) { s = max(s, smoothstep(0.02, 0.008, abs(dot(l, vec2(-u.y, u.x))) + al2 * 0.05) * step(al2, 0.35)); } }
		s = max(s, smoothstep(0.34, 0.22, r + (jag - 0.5) * 0.35)); float run = smoothstep(0.03, 0.012, abs(p.x - (h(vec2(3.0, 3.0)) - 0.5) * 0.4)) * step(0.0, p.y) * smoothstep(0.2 + 0.7 * clamp(age, 0.0, 1.0), 0.1, p.y); s = max(s, run);
		col = mix(vec3(0.11, 0.002, 0.003), vec3(0.035, 0.002, 0.002), clamp(age * 0.25, 0.0, 1.0)); al = s * 0.96; ROUGHNESS = mix(0.12, 0.6, clamp(age * 0.1, 0.0, 1.0)); SPECULAR = 0.7; }
	else if (kind < 4.5) { float q = r + (f3(p * 5.0) - 0.5) * 0.6; col = vec3(0.012); al = smoothstep(0.95, 0.2, q) * 0.92; }
	else if (kind > 5.5) { float w = 0.62 + 0.3 * (f3(vec2(p.y * 1.7, 4.0)) - 0.5); float streak = f3(vec2(p.x * 11.0, p.y * 0.7)); al = smoothstep(w, w - 0.35, abs(p.x)) * smoothstep(1.0, 0.55, abs(p.y)) * smoothstep(0.22, 0.52, streak + 0.12) * 0.94; col = mix(vec3(0.10, 0.002, 0.003), vec3(0.045, 0.002, 0.002), streak); ROUGHNESS = 0.6 + 0.25 * streak; SPECULAR = 0.2; }
	else { float q = r + (f3(p * 3.0) - 0.5) * 0.35; al = smoothstep(clamp(age * 0.14, 0.05, 0.85), clamp(age * 0.14, 0.05, 0.85) - 0.05, q) * 0.97; col = vec3(0.07, 0.001, 0.002); ROUGHNESS = 0.06; SPECULAR = 0.8; }
	ALBEDO = col; ALPHA = clamp(al, 0.0, 1.0) * smoothstep(1.0, 0.9, max(abs(p.x), abs(p.y)));
}
