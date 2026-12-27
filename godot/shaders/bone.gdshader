shader_type spatial;
// Living bone: baked crevice shading (COLOR.r) and thickness (COLOR.g), with mottling, pores and gloss worked out per pixel.
uniform vec3 pale : source_color = vec3(0.80, 0.70, 0.58);
uniform vec3 warm : source_color = vec3(0.72, 0.50, 0.40);
uniform vec3 crevice : source_color = vec3(0.50, 0.16, 0.14);
uniform float gore : hint_range(0.0, 1.0) = 0.35;
uniform vec4 chips[8];   // rest position and size of each bullet mark
varying vec3 v_o;
varying vec2 v_b;
varying mat3 v_turn;
float h3(vec3 p) { p = fract(p * 0.3183099 + 0.1); p *= 17.0; return fract(p.x * p.y * p.z * (p.x + p.y + p.z)); }
float vn(vec3 x) { vec3 i = floor(x), f = fract(x); f = f * f * (3.0 - 2.0 * f); return mix(mix(mix(h3(i), h3(i + vec3(1, 0, 0)), f.x), mix(h3(i + vec3(0, 1, 0)), h3(i + vec3(1, 1, 0)), f.x), f.y), mix(mix(h3(i + vec3(0, 0, 1)), h3(i + vec3(1, 0, 1)), f.x), mix(h3(i + vec3(0, 1, 1)), h3(i + vec3(1, 1, 1)), f.x), f.y), f.z); }
float fbm(vec3 p) { return 0.5 * vn(p) + 0.25 * vn(p * 2.03 + 7.0) + 0.125 * vn(p * 4.1 + 3.0) + 0.0625 * vn(p * 8.3); }
void vertex() { v_o = CUSTOM0.xyz; v_b = COLOR.rg; vec3 a = CUSTOM1.xyz, t = normalize(TANGENT + vec3(1e-7)), n = normalize(NORMAL + vec3(1e-7)), r = normalize(CUSTOM2.xyz + vec3(1e-7)); v_turn = mat3(MODELVIEW_MATRIX) * mat3(t, cross(n, t), n) * transpose(mat3(a, cross(r, a), r)); }   // rest space to view space, from how the skeleton turned this point
void fragment() {
	float big = fbm(v_o * 38.0), fine = fbm(v_o * vec3(260.0, 120.0, 260.0)), cav = smoothstep(0.2, 0.95, v_b.x), fw = length(fwidth(v_o));
	float lod = 1.0 - smoothstep(0.00035, 0.0011, fw);
	vec3 alb = mix(pale, warm, clamp(smoothstep(0.3, 0.72, big) * 0.6 + (fine - 0.45) * 0.45, 0.0, 1.0));
	alb = mix(crevice, alb, mix(1.0, cav, 0.9));
	float bl = smoothstep(0.52, 0.62, fbm(v_o * 24.0 + 40.0) + 0.12 * (1.0 - cav)) * gore; alb = mix(alb, vec3(0.16, 0.012, 0.012), bl);
	float hit = 0.0; for (int i = 0; i < 8; i++) { if (chips[i].w > 0.0) { hit = max(hit, 1.0 - smoothstep(0.55, 1.0, length(v_o - chips[i].xyz) / chips[i].w + (fine - 0.45) * 0.8)); } } alb = mix(alb, vec3(0.07, 0.008, 0.008), hit);
	if (lod > 0.0) {
		float e = 0.00022; vec3 k = vec3(300.0, 150.0, 300.0); float h0 = fbm(v_o * k);
		vec3 g = vec3(fbm((v_o + vec3(e, 0, 0)) * k) - h0, fbm((v_o + vec3(0, e, 0)) * k) - h0, fbm((v_o + vec3(0, 0, e)) * k) - h0) / e * 0.00016 * lod;
		g = v_turn * g; NORMAL = normalize(NORMAL - (g - dot(g, NORMAL) * NORMAL));
	}
	ALBEDO = alb; ROUGHNESS = clamp(0.42 + (fine - 0.45) * 0.4 + (1.0 - cav) * 0.25 - 0.2 * bl, 0.18, 1.0); SPECULAR = 0.5 * cav; AO = v_b.x; AO_LIGHT_AFFECT = 0.4;
	BACKLIGHT = vec3(0.5, 0.16, 0.08) * (1.0 - smoothstep(0.05, 0.5, v_b.y)) * cav;
}
