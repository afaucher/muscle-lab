shader_type spatial;
// Living bone: baked crevice shading (COLOR.r) and thickness (COLOR.g), with mottling, pores and gloss worked out per pixel.
uniform vec3 pale : source_color = vec3(0.80, 0.70, 0.58);
uniform vec3 warm : source_color = vec3(0.72, 0.50, 0.40);
uniform vec3 crevice : source_color = vec3(0.50, 0.16, 0.14);
uniform float gore : hint_range(0.0, 1.0) = 0.35;
uniform vec4 chips[8];   // rest position and size of each bullet mark
instance uniform vec4 jaw = vec4(0.0); instance uniform vec4 head_x = vec4(1.0, 0.0, 0.0, 0.0); instance uniform vec4 head_y = vec4(0.0, 1.0, 0.0, 0.0); instance uniform vec4 head_z = vec4(0.0, 0.0, 1.0, 0.0);
#include "res://shaders/jaw.gdshaderinc"
#ifdef SEVER
#include "res://shaders/sever.gdshaderinc"
varying flat float v_limb;
#endif
#ifdef CRACK   // face.gd makes this version for a demon whose skull is broken; the others keep the cheaper one
uniform vec4 holes[8];   // rest position and radius
uniform vec3 inward[8];  // which way is into the skull there
#endif
varying vec3 v_o;
varying vec2 v_b;
varying mat3 v_turn;
float h3(vec3 p) { p = fract(p * 0.3183099 + 0.1); p *= 17.0; return fract(p.x * p.y * p.z * (p.x + p.y + p.z)); }
float vn(vec3 x) { vec3 i = floor(x), f = fract(x); f = f * f * (3.0 - 2.0 * f); return mix(mix(mix(h3(i), h3(i + vec3(1, 0, 0)), f.x), mix(h3(i + vec3(0, 1, 0)), h3(i + vec3(1, 1, 0)), f.x), f.y), mix(mix(h3(i + vec3(0, 0, 1)), h3(i + vec3(1, 0, 1)), f.x), mix(h3(i + vec3(0, 1, 1)), h3(i + vec3(1, 1, 1)), f.x), f.y), f.z); }
float fbm(vec3 p) { return 0.5 * vn(p) + 0.25 * vn(p * 2.03 + 7.0) + 0.125 * vn(p * 4.1 + 3.0) + 0.0625 * vn(p * 8.3); }
void vertex() {
#ifdef SEVER
	v_limb = UV.y;
#endif
 if (CUSTOM0.w > 0.5) { jaw_move(VERTEX, NORMAL, TANGENT, CUSTOM0.xyz, 1.0, 0.0, jaw, head_x, head_y, head_z); } v_o = CUSTOM0.xyz; v_b = COLOR.rg; vec3 a = CUSTOM1.xyz, t = normalize(TANGENT + vec3(1e-7)), n = normalize(NORMAL + vec3(1e-7)), r = normalize(CUSTOM2.xyz + vec3(1e-7)); v_turn = mat3(MODELVIEW_MATRIX) * mat3(t, cross(n, t), n) * transpose(mat3(a, cross(r, a), r)); }   // rest space to view space, from how the skeleton turned this point
void fragment() {
#ifdef SEVER
	if (severed(v_o, v_limb, (fbm(v_o * 300.0) - 0.45) * 0.02 - 0.012) < 0.0) { discard; }   // the bone sticks out a little
#endif
	float big = fbm(v_o * 38.0), fine = fbm(v_o * vec3(260.0, 120.0, 260.0)), cav = smoothstep(0.2, 0.95, v_b.x), fw = length(fwidth(v_o));
	float lod = 1.0 - smoothstep(0.00035, 0.0011, fw);
	vec3 alb = mix(pale, warm, clamp(smoothstep(0.3, 0.72, big) * 0.6 + (fine - 0.45) * 0.45, 0.0, 1.0));
	alb = mix(crevice, alb, mix(1.0, cav, 0.9));
	float bl = smoothstep(0.52, 0.62, fbm(v_o * 24.0 + 40.0) + 0.12 * (1.0 - cav)) * gore; alb = mix(alb, vec3(0.16, 0.012, 0.012), bl);
	float hit = 0.0; for (int i = 0; i < 8; i++) { if (chips[i].w > 0.0) { hit = max(hit, 1.0 - smoothstep(0.55, 1.0, length(v_o - chips[i].xyz) / chips[i].w + (fine - 0.45) * 0.8)); } } alb = mix(alb, vec3(0.07, 0.008, 0.008), hit);
#ifdef CRACK
	float raw = 0.0;   // spongy bone laid open at the edge
	for (int i = 0; i < 8; i++) { if (holes[i].w > 0.0) {
		vec3 d = v_o - holes[i].xyz; float in_ = dot(d, inward[i]); vec3 f = d - inward[i] * in_; float R = holes[i].w, rr = length(f); if (rr > R * 6.0 || in_ < -0.022 || in_ > 0.030) { continue; }
		vec3 ax = normalize(cross(inward[i], abs(inward[i].y) < 0.8 ? vec3(0, 1, 0) : vec3(1, 0, 0))), ay = cross(inward[i], ax); float an = atan(dot(f, ay), dot(f, ax)); float s0 = h3(holes[i].xyz * 911.0);
		float saw = abs(fract(an / TAU * 7.0 + s0) - 0.5) * 2.0, saw2 = abs(fract(an / TAU * 17.0 + s0 * 5.0) - 0.5) * 2.0; float q = rr / R + (saw - 0.5) * 0.36 + (saw2 - 0.5) * 0.14 + (fine - 0.45) * 0.4 + smoothstep(0.0015, 0.0055, in_) * 0.26;   // jagged, and smaller through the inner layer so the thickness shows
		if (q < 1.0) { discard; }
		raw = max(raw, 1.0 - smoothstep(1.06, 1.26, q)); if (!FRONT_FACING) { raw = max(raw, 1.0 - smoothstep(1.4, 2.2, rr / R)); }
		alb = mix(alb, vec3(0.20, 0.010, 0.008), (1.0 - smoothstep(1.1, 2.3, q + (big - 0.45) * 1.6)) * 0.75);   // blood round it
		for (int j = 0; j < 6; j++) { float fj = float(j); float dir = (fj + 0.75 * h3(vec3(fj, s0 * 31.0, 3.0))) / 6.0 * TAU - PI; float len = R * (1.9 + 3.6 * h3(vec3(fj, 5.0, s0 * 17.0)));   // cracks running out from it
			float bend = (vn(vec3(rr * 330.0, fj * 7.0, s0 * 9.0)) - 0.5) * 0.0055 * smoothstep(R, R * 2.5, rr) + (vn(vec3(rr * 1500.0, fj * 3.0, s0)) - 0.5) * 0.0011; float da = mod(an - dir + PI, TAU) - PI; float off = abs(sin(da)) * rr; if (cos(da) < 0.0) { continue; }
			float wide = 0.00085 * (1.0 - rr / len); if (wide > 0.0) { float line = 1.0 - smoothstep(wide * 0.45, wide + fw * 0.6, abs(off * sign(da) + bend)); alb = mix(alb, vec3(0.045, 0.004, 0.004), line * 0.92); alb = mix(alb, alb * 1.25, (1.0 - smoothstep(wide, wide * 3.0, abs(off * sign(da) + bend - wide * 2.0))) * (1.0 - line) * 0.5); } }
	} }
	alb = mix(alb, mix(vec3(0.085, 0.005, 0.004), vec3(0.30, 0.10, 0.06), smoothstep(0.45, 0.68, fbm(v_o * 900.0))), raw); if (!FRONT_FACING) { NORMAL = -NORMAL; alb *= 0.7; }
#endif
	if (lod > 0.0) {
		float e = 0.00022; vec3 k = vec3(300.0, 150.0, 300.0); float h0 = fbm(v_o * k);
		vec3 g = vec3(fbm((v_o + vec3(e, 0, 0)) * k) - h0, fbm((v_o + vec3(0, e, 0)) * k) - h0, fbm((v_o + vec3(0, 0, e)) * k) - h0) / e * 0.00016 * lod;
		g = v_turn * g; NORMAL = normalize(NORMAL - (g - dot(g, NORMAL) * NORMAL));
	}
	ALBEDO = alb; ROUGHNESS = clamp(0.42 + (fine - 0.45) * 0.4 + (1.0 - cav) * 0.25 - 0.2 * bl, 0.18, 1.0); SPECULAR = 0.5 * cav; AO = v_b.x; AO_LIGHT_AFFECT = 0.4;
	BACKLIGHT = vec3(0.5, 0.16, 0.08) * (1.0 - smoothstep(0.05, 0.5, v_b.y)) * cav;
}
