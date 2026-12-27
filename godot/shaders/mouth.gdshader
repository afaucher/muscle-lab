shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_disabled;
// Teeth, gums, tongue, throat and spit of one demon, in one mesh made by faceexport.py. The node sits in rest space under the head.
//   COLOR r = baked crevice shading, g = what it is (0 tooth, 1 gum, 2 tongue, 3 lining, 4 spit, divided by 4), b = share of the jaw's movement, a = which tooth / 31
//   UV    tooth: x = 0 at the gum .. 1 at the tip    tongue: x = 0 root .. 1 tip    lining: x = 0 down the throat .. 1 at the front
#include "res://shaders/jaw.gdshaderinc"
instance uniform vec4 jaw = vec4(0.0);
instance uniform vec4 tongue = vec4(0.0);          // lift, stick out, curl the tip, sideways
instance uniform float seed = 0.0;
instance uniform int lost = 0;                     // one bit per tooth that is gone
instance uniform float life : hint_range(0.0, 1.0) = 1.0;
varying vec3 r; varying vec4 c; varying flat int kind; varying flat float id; varying mat3 turn; varying float spun;
float h1(float x) { return fract(sin(x * 127.1 + 11.7) * 43758.5453); }
float h3(vec3 p) { p = fract(p * 0.1031); p += dot(p, p.zyx + 31.32); return fract((p.x + p.y) * p.z); }
float vn(vec3 x) { vec3 i = floor(x), f = x - i; f = f * f * (3.0 - 2.0 * f); return mix(mix(mix(h3(i), h3(i + vec3(1, 0, 0)), f.x), mix(h3(i + vec3(0, 1, 0)), h3(i + vec3(1, 1, 0)), f.x), f.y), mix(mix(h3(i + vec3(0, 0, 1)), h3(i + vec3(1, 0, 1)), f.x), mix(h3(i + vec3(0, 1, 1)), h3(i + vec3(1, 1, 1)), f.x), f.y), f.z); }
float fbm(vec3 p) { return 0.55 * vn(p) + 0.28 * vn(p * 2.03 + 7.0) + 0.17 * vn(p * 4.1 + 3.0); }
void vertex() {
	kind = int(COLOR.g * 4.0 + 0.5); id = floor(COLOR.a * 31.0 + 0.5); r = VERTEX; c = COLOR; float w = COLOR.b; vec3 p = VERTEX;
	if (kind == 0) {   // no two demons have the same teeth
		float a = h1(id + seed * 17.0), b = h1(id * 3.1 + seed * 29.0); float low = w > 0.5 ? 1.0 : -1.0; p.y += low * UV.x * (a * a * 0.0034 - 0.0010); p.x += (b - 0.5) * 0.0013 * UV.x; p.z += (h1(id * 5.7 + seed) - 0.5) * 0.0016 * UV.x;
		if (((lost >> int(id)) & 1) == 1) { p.y -= low * UV.x * 0.0085; p.xz = mix(p.xz, p.xz * 0.985, UV.x); }   // a stump
	} else if (kind == 2) {
		float s = UV.x; float f = s * s; float mid = sin(PI * min(s * 1.1, 1.0)); p.y += tongue.x * 0.013 * mid + tongue.z * 0.014 * f * s - tongue.y * 0.010 * f; p.z += tongue.y * 0.034 * f - tongue.z * 0.005 * f; p.x += tongue.w * 0.010 * f; p.x *= 1.0 - 0.22 * tongue.y * f;
	} else if (kind == 4) {
		float gap = max(jaw.x, 0.0); float snap = 0.16 + 0.30 * h1(id + seed * 7.0); float t = UV.x; if (gap < 0.05 || gap > snap || life < 0.5) { p = vec3(0.0 / 0.0); }
		else { p.z += 0.005 * sin(PI * t) * h1(id + seed) - 0.002; }
	}
	VERTEX = p + jaw_shift(p, w, 0.0, jaw); NORMAL = jaw_spin(NORMAL, vec3(1, 0, 0), max(jaw.x, 0.0) * w); turn = MODELVIEW_NORMAL_MATRIX; spun = max(jaw.x, 0.0) * w;
}
void fragment() {
	vec3 n = normalize(NORMAL); if (!FRONT_FACING) { n = -n; } float fw = length(fwidth(r)); float near = 1.0 - smoothstep(0.0003, 0.0012, fw);
	float ao = c.r; vec3 alb; float rough; float spec = 0.5; vec3 k; float deep; vec3 back = vec3(0.0); vec3 q = r + seed * 0.37;
	float wet = smoothstep(0.35, 0.65, fbm(q * vec3(150.0, 60.0, 150.0) + 9.0)); float gore = smoothstep(0.52, 0.66, fbm(q * vec3(75.0, 38.0, 75.0) + 21.0));
	float cave = mix(0.30, 1.0, smoothstep(0.015, 0.070, r.z));   // the further in, the darker
	if (kind == 0) {
		float t = UV.x; float a = h1(id * 1.7 + seed * 41.0); float streak = fbm(q * vec3(900.0, 110.0, 900.0)); float stain = smoothstep(0.75, 0.0, t + (streak - 0.5) * 0.7);
		alb = mix(vec3(0.62, 0.50, 0.30), vec3(0.44, 0.29, 0.12), a * 0.8); alb = mix(alb, vec3(0.17, 0.085, 0.03), stain * 0.85); alb = mix(alb, vec3(0.52, 0.47, 0.36), smoothstep(0.72, 1.0, t) * 0.55);
		alb = mix(alb, vec3(0.055, 0.03, 0.015), smoothstep(0.60, 0.72, fbm(q * 420.0 + a * 9.0)) * (0.35 + 0.65 * stain)); if (a > 0.90) { alb *= vec3(0.42, 0.36, 0.30); }
		float bl = smoothstep(0.34, 0.0, t + (streak - 0.5) * 0.35) * 0.85 + gore * 0.55 * smoothstep(1.0, 0.3, t); alb = mix(alb, vec3(0.13, 0.006, 0.005), clamp(bl, 0.0, 0.92)); if (((lost >> int(id)) & 1) == 1) { alb = mix(alb, vec3(0.10, 0.012, 0.008), smoothstep(0.3, 1.0, t)); }
		rough = mix(0.30, 0.10, wet) + 0.10 * (streak - 0.5); k = vec3(700.0, 130.0, 700.0); deep = 0.00007; back = vec3(0.20, 0.13, 0.06) * smoothstep(0.4, 1.0, t); ao = mix(ao, 1.0, 0.25);
	} else if (kind == 1) {
		float vein = smoothstep(0.045, 0.0, abs(fbm(q * vec3(190.0, 120.0, 190.0)) - 0.48)); alb = mix(vec3(0.20, 0.018, 0.020), vec3(0.33, 0.055, 0.050), fbm(q * 210.0)); alb = mix(alb, vec3(0.055, 0.006, 0.014), vein * 0.55 + smoothstep(0.75, 0.35, ao) * 0.6); alb = mix(alb, vec3(0.10, 0.004, 0.004), gore * 0.7);
		rough = mix(0.32, 0.12, wet); k = vec3(620.0); deep = 0.00011; back = vec3(0.25, 0.03, 0.02);
	} else if (kind == 2) {
		float s = UV.x; float pap = fbm(q * vec3(1300.0, 1300.0, 900.0)); float top = smoothstep(0.55, 0.9, UV.y); alb = mix(vec3(0.17, 0.018, 0.020), vec3(0.34, 0.075, 0.070), pap); alb = mix(alb, vec3(0.30, 0.20, 0.13), top * smoothstep(0.42, 0.62, fbm(q * 130.0)) * smoothstep(0.95, 0.4, s) * 0.55); alb = mix(alb, vec3(0.09, 0.004, 0.006), gore * 0.6);
		rough = mix(0.36, 0.13, wet); k = vec3(1300.0, 1300.0, 800.0); deep = 0.00016; back = vec3(0.35, 0.05, 0.03); cave = mix(0.22, 1.0, smoothstep(0.05, 0.75, s));
	} else if (kind == 3) {
		alb = mix(vec3(0.15, 0.010, 0.012), vec3(0.27, 0.035, 0.032), fbm(q * vec3(160.0, 420.0, 160.0))); alb = mix(alb, vec3(0.06, 0.003, 0.005), gore * 0.7); rough = mix(0.35, 0.13, wet); k = vec3(260.0, 700.0, 260.0); deep = 0.00018; cave = 0.10 + 0.90 * UV.x;
	} else { alb = vec3(0.30, 0.24, 0.20); rough = 0.05; spec = 0.8; k = vec3(1.0); deep = 0.0; cave = 1.0; back = vec3(0.5, 0.4, 0.35); }
	if (near > 0.0 && deep > 0.0) {
		float e = 0.00025; float h0 = fbm(q * k); vec3 g = vec3(fbm((q + vec3(e, 0, 0)) * k) - h0, fbm((q + vec3(0, e, 0)) * k) - h0, fbm((q + vec3(0, 0, e)) * k) - h0) / e * deep * near;
		g = turn * jaw_spin(g, vec3(1, 0, 0), spun); n = normalize(n - (g - dot(g, n) * n));
	}
	float shade = cave * mix(0.22, 1.0, smoothstep(0.15, 0.9, ao)); wet *= 0.4 + 0.6 * life;
	ALBEDO = alb * mix(vec3(0.30, 0.10, 0.10), vec3(1.0), shade) * mix(0.45, 1.0, cave); EMISSION = alb * vec3(1.0, 0.45, 0.4) * 0.11 * cave * ao * float(kind != 4); NORMAL = n;   // the glow stands in for light bouncing about between wet red walls
	ROUGHNESS = clamp(rough + 0.25 * (1.0 - life), 0.05, 1.0); SPECULAR = spec * mix(0.25, 1.0, shade); AO = shade; AO_LIGHT_AFFECT = 0.65; BACKLIGHT = back * shade;
}
