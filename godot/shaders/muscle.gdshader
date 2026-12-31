shader_type spatial;
#define WOUNDS
// demon_view.gd makes a second version with MERGED in place of WOUNDS: every unhurt muscle in one mesh, no holes to cut.
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
// Wet skinless muscle for Godot 4 (Forward+). Same look and same baked data as muscle-shader.js.
//
// VERTEX DATA (muscle_mesh.gd builds all of this from godot_verts.bin + f.bin)
//   VERTEX, NORMAL     deformed each frame however you like
//   COLOR.r            tendon mask, 0 = meat, 1 = tendon
//   COLOR.g            baked crevice shading, 1 = open, 0 = buried
//   CUSTOM0  RGBA_FLOAT   xyz = fibre direction at rest, unit length, in mesh space;  w = da/dx (see CUSTOM2)
//   CUSTOM1  RGBA_FLOAT   xyz = rest position, mesh space, metres;                    w = db/dx
//   CUSTOM2  RGBA_FLOAT   x,y = a,b: which fibre this is; z = s: metres along the fibre; w = random 0..1 per muscle
//   da/dx and db/dx are how fast a and b change across the fibres, along cross(NORMAL, fibre).
//
// The fibre pattern is a function of CUSTOM2 only and the wounds of CUSTOM1 only, so both stick to the flesh under any
// deformation. CUSTOM2 is needed: without it there are no fibres.
//
// FIBRE DIRECTION WHEN DEFORMED. The highlight stretch and relief need the current direction. CUSTOM data is not
// touched by Skeleton3D, blend shapes or soft bodies. So either
//   - put the fibre direction in ARRAY_TANGENT as well (xyz = direction, w = 1) and set fibre_in_tangent = true: Godot
//     skins tangents with the normals; or, if you rebuild vertices yourself, write the turned direction there; or
//   - leave fibre_in_tangent false: CUSTOM0 is used and flattened onto the current normal. Good for bulging and small
//     bends, wrong once the limb has turned a long way relative to the mesh node.

group_uniforms state;
instance uniform float activation : hint_range(0.0, 1.0) = 0.0;   // resting dark red .. hot orange-yellow
instance uniform float seized : hint_range(0.0, 1.0) = 0.0;       // cramped: cool blue-violet
instance uniform float selected : hint_range(0.0, 1.0) = 0.0;     // warm outline
// wounds: xyz = centre in REST space (mesh space, metres), w = radius in metres, 0 = none
instance uniform vec4 wound = vec4(0.0);
instance uniform vec4 wound_2 = vec4(0.0);
instance uniform vec4 wound_3 = vec4(0.0);
instance uniform float wound_age : hint_range(0.0, 1.0) = 0.0;    // 0 = fresh and running, 1 = dark and clotted
instance uniform vec4 drive = vec4(0.0);      // mesh space: xyz = how far the loose flesh lags, w = how much it swells, metres
instance uniform vec3 tear = vec3(0.0, -1.0, 0.0);   // cut right through: x = where along the fibres, y = half the gap (below 0 = whole), z = how far the ends pull back
// the jaw (see jaw.gdshaderinc). COLOR.b = share of its movement, 1 - COLOR.a = lips; both put there by DemonFace.fit()
instance uniform vec4 jaw = vec4(0.0); instance uniform vec4 head_x = vec4(1.0, 0.0, 0.0, 0.0); instance uniform vec4 head_y = vec4(0.0, 1.0, 0.0, 0.0); instance uniform vec4 head_z = vec4(0.0, 0.0, 1.0, 0.0);
#include "res://shaders/jaw.gdshaderinc"
#ifdef SEVER   // only for a demon that has lost a limb
#include "res://shaders/sever.gdshaderinc"
varying flat float v_limb;
#endif
#ifdef MERGED
uniform sampler2D state : filter_nearest, repeat_disable;   // one column per part; row 0 = drive, row 1 = effort, seized, drawn elsewhere
varying flat vec2 v_state;
#endif
group_uniforms look;
uniform bool fibre_in_tangent = true;
uniform float wetness : hint_range(0.0, 1.0) = 1.0;
uniform float relief : hint_range(0.0, 2.0) = 1.0;
uniform float shade : hint_range(0.0, 2.0) = 1.0;
uniform float glow : hint_range(0.0, 4.0) = 1.0;                  // light given off by hard-working or selected muscle
uniform float viewer_glint : hint_range(0.0, 1.0) = 0.0;          // fake lamp by the camera, only seen in the wet film
uniform bool wound_holes = true;                                 // cut the middle of a wound right through (see note at discard)
uniform vec3 meat_dark = vec3(0.058, 0.0018, 0.0026);             // all colours are linear
uniform vec3 meat_light = vec3(0.27, 0.0135, 0.0105);
uniform vec3 tendon_dark = vec3(0.50, 0.36, 0.22);
uniform vec3 tendon_light = vec3(0.80, 0.70, 0.54);

varying vec4 v_fib;      // a, b, s, seed
varying vec4 v_rest;     // rest position, db/dx
varying vec4 v_along;    // fibre direction in view space, da/dx
varying vec3 v_across;   // across the fibres in view space
varying vec2 v_mask;     // tendon, crevice shading
varying mat3 v_turn;     // rest space to view space, for the wound relief
// handed from fragment() to light()
varying vec3 f_film_n;
varying vec4 f_a;        // base roughness, film amount, film roughness, tendon
varying vec2 f_b;        // openness, seized

float mh(vec3 p) { p = fract(p * 0.1031); p += dot(p, p.zyx + 31.32); return fract((p.x + p.y) * p.z); }
vec3 mh3(vec2 p) { vec3 q = fract(p.xyx * vec3(0.1031, 0.1030, 0.0973)); q += dot(q, q.yxz + 33.33); return fract((q.xxy + q.yzz) * q.zyx); }

vec3 unit(vec3 v, vec3 spare) { float l = dot(v, v); return l > 1e-14 && l < 1e14 ? v * inversesqrt(l) : spare; }   // flesh crushed flat in a fall has no direction of its own
// value noise: x = value 0..1, yzw = its gradient, so relief costs no extra samples
vec4 mn(vec3 x) {
	vec3 i = floor(x); vec3 f = x - i; vec3 u = f * f * (3.0 - 2.0 * f); vec3 du = 6.0 * f * (1.0 - f);
	float a = mh(i); float b = mh(i + vec3(1.0, 0.0, 0.0)); float c = mh(i + vec3(0.0, 1.0, 0.0)); float d = mh(i + vec3(1.0, 1.0, 0.0));
	float e = mh(i + vec3(0.0, 0.0, 1.0)); float f1 = mh(i + vec3(1.0, 0.0, 1.0)); float g = mh(i + vec3(0.0, 1.0, 1.0)); float h = mh(i + vec3(1.0, 1.0, 1.0));
	float k1 = b - a; float k2 = c - a; float k3 = e - a; float k4 = a - b - c + d; float k5 = a - c - e + g; float k6 = a - b - e + f1; float k7 = -a + b + c - d + e - f1 - g + h;
	return vec4(a + k1 * u.x + k2 * u.y + k3 * u.z + k4 * u.x * u.y + k5 * u.y * u.z + k6 * u.z * u.x + k7 * u.x * u.y * u.z,
		du * vec3(k1 + k4 * u.y + k6 * u.z + k7 * u.y * u.z, k2 + k5 * u.z + k4 * u.x + k7 * u.z * u.x, k3 + k6 * u.x + k5 * u.y + k7 * u.x * u.y));
}

// bundles: cells across the fibres whose walls drift along them. x = distance to the wall, yz = gradient, w = id
vec4 bundles(vec2 p, float s) {
	vec2 i = floor(p); vec2 f = p - i; float d1 = 9.0; float d2 = 9.0; float id = 0.0; vec2 g1 = vec2(0.0); vec2 g2 = vec2(0.0);
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 c = vec2(float(x), float(y)); vec3 r = mh3(i + c + 17.0);
			vec2 v = c + 0.5 + 0.36 * sin(r.xy * 6.283 + s * (r.z - 0.35) * 1.7 + vec2(0.0, 1.6)) - f; float d = dot(v, v);
			if (d < d1) { d2 = d1; g2 = g1; d1 = d; g1 = v; id = r.z; } else if (d < d2) { d2 = d; g2 = v; }
		}
	}
	d1 = sqrt(d1); d2 = sqrt(d2);
	return vec4(d2 - d1, g1 / max(d1, 0.001) - g2 / max(d2, 0.001), id);
}

const float OVER_BONE = 0.0035;   // metres
void vertex() {
#ifdef MERGED
	int part = int(UV.x + 0.5); vec4 push = texelFetch(state, ivec2(part, 0), 0); vec4 mood = texelFetch(state, ivec2(part, 1), 0); v_state = mood.xy;
#else
	vec4 push = drive;
#endif
	if (COLOR.b > 0.0 || COLOR.a < 1.0) { jaw_move(VERTEX, NORMAL, TANGENT, CUSTOM1.xyz, COLOR.b, 1.0 - COLOR.a, jaw, head_x, head_y, head_z); }
#ifdef SEVER
	v_limb = UV.y;
#endif
	vec3 rest_t = unit(CUSTOM0.xyz, vec3(0.0, 1.0, 0.0));
	vec3 n = unit(NORMAL, vec3(0.0, 1.0, 0.0));
	vec3 t = rest_t;
	if (fibre_in_tangent) { t = TANGENT.xyz; }
	t -= n * dot(t, n);
	t = dot(t, t) > 1e-8 ? normalize(t) : normalize(cross(n, abs(n.x) < 0.7 ? vec3(1.0, 0.0, 0.0) : vec3(0.0, 1.0, 0.0)));
	vec3 b = cross(n, t);
	float belly = 1.0 - smoothstep(0.05, 0.75, COLOR.r);
	float away = clamp((floor(CUSTOM2.w) - 127.0) / 120.0, -1.0, 1.0);   // 1 = this face looks out of the limb, -1 = it lies on something
	VERTEX += belly * (push.xyz + n * (push.w * away));
#ifdef MERGED
	if (mood.z > 0.5) { VERTEX = vec3(0.0 / 0.0); }
#endif
#ifdef WOUNDS
	if (tear.y >= 0.0) {
		float ds = CUSTOM2.z - tear.x; float near = exp(-abs(ds) / 0.045);
		VERTEX += t * sign(ds) * tear.z * near + n * tear.z * 0.35 * near * (1.0 - exp(-abs(ds) / 0.012)) * belly;
	}
#endif
	// The face's muscles are thin sheets lying in the skull's surface. They are drawn a little nearer the eye than they are, so the bone never shows through in crawling patches.
	// Moving along the line of sight changes nothing but the depth. Not for faces turned away, nor for shadows. layers/skull.py measures it.
	if (!IN_SHADOW_PASS && CUSTOM1.y > 1.47) {
		vec3 eye = (inverse(MODELVIEW_MATRIX) * vec4(0.0, 0.0, 0.0, 1.0)).xyz - VERTEX; float far = length(eye);
		VERTEX += eye / max(far, 0.001) * min(OVER_BONE, far * 0.1) * smoothstep(1.47, 1.50, CUSTOM1.y) * smoothstep(-0.1, 0.15, dot(n, eye) / max(far, 0.001));
	}
	mat3 mv = mat3(MODELVIEW_MATRIX);
	v_along = vec4(mv * t, CUSTOM0.w);
	v_across = mv * b;
	v_rest = CUSTOM1;
	v_fib = vec4(CUSTOM2.xyz, fract(CUSTOM2.w));
	v_mask = COLOR.rg;
	// smallest turn that takes the rest fibre direction to the current one
	vec3 w = cross(rest_t, t); float c = dot(rest_t, t); float k = 1.0 / max(1.0 + c, 0.05);
	v_turn = mv * mat3(vec3(c + k * w.x * w.x, k * w.x * w.y + w.z, k * w.x * w.z - w.y), vec3(k * w.x * w.y - w.z, c + k * w.y * w.y, k * w.y * w.z + w.x), vec3(k * w.x * w.z + w.y, k * w.y * w.z - w.x, c + k * w.z * w.z));
	// Godot stretches reflections along TANGENT, and muscle stretches them across its fibres
	TANGENT = b;
	BINORMAL = t;
}

void fragment() {
#ifdef SEVER
	float sev = severed(v_rest.xyz, v_limb, (mn(vec3(v_fib.xy * 500.0, 5.0)).x - 0.5) * 0.022 + (mn(v_rest.xyz * 90.0).x - 0.5) * 0.014);
	if (sev < 0.0) { discard; }
#endif
	vec3 smooth_n = unit(NORMAL, VIEW);
	#ifdef MERGED
	float act = clamp(v_state.x, 0.0, 1.0); float seize = clamp(v_state.y, 0.0, 1.0);
#else
	float act = clamp(activation, 0.0, 1.0); float seize = clamp(seized, 0.0, 1.0);
#endif
	float wet = wetness;
	float mask = v_mask.x;
	float ao = FRONT_FACING ? v_mask.y : 0.35;
	float cav = smoothstep(0.03, 0.62, ao);
	float seed = v_fib.w;

	// ---- wounds, in rest space
	float w_soak = 0.0; float w_in = 0.0; float w_core = 0.0; float w_rim = 0.0; vec3 w_grad = vec3(0.0);
#ifdef WOUNDS
	if (wound.w + wound_2.w + wound_3.w > 0.0) {
		vec4 ws[3] = { wound, wound_2, wound_3 };
		// torn edge: ragged across the fibres, long along them
		float rag = mn(vec3(v_fib.xy * 420.0, v_fib.z * 60.0) + 11.0).x - 0.5;
		float rag2 = mn(v_rest.xyz * 130.0).x - 0.5;
		for (int i = 0; i < 3; i++) {
			if (ws[i].w > 0.0) {
				vec3 d = v_rest.xyz - ws[i].xyz; float l = length(d); float q = l / ws[i].w + rag * 0.45 + rag2 * 0.35;
				float inside = 1.0 - smoothstep(0.82, 1.0, q);
				w_soak = max(w_soak, 1.0 - smoothstep(0.9, 2.1, q + rag * 0.5));
				w_in = max(w_in, inside);
				w_core = max(w_core, 1.0 - smoothstep(0.35, 0.72, q));
				w_rim = max(w_rim, smoothstep(0.6, 0.85, q) * (1.0 - smoothstep(0.95, 1.12, q)));
				float rim = smoothstep(0.45, 0.9, q) * (1.0 - smoothstep(0.9, 1.15, q));
				w_grad += d / max(l, 1e-4) * (rim * 1.7 - 0.5 * smoothstep(0.95, 1.1, q) * (1.0 - smoothstep(1.1, 1.5, q)));
			}
		}
		// Holes need cull_disabled (set above) so that the far wall shows. discard switches off early depth rejection
		// for this material, so if you never use holes delete the next line.
		if (wound_holes && w_core > 0.8) { discard; }
	}
	if (tear.y >= 0.0) {
		float rg = mn(vec3(v_fib.xy * 700.0, 3.0)).x - 0.5; float rg2 = mn(vec3(v_fib.xy * 190.0, 9.0)).x - 0.5;
		float q = (abs(v_fib.z - tear.x) + rg * 0.012 + rg2 * 0.014) / max(tear.y, 0.003);
		if (q < 1.0) { discard; }
		w_in = max(w_in, 1.0 - smoothstep(1.0, 1.7, q)); w_soak = max(w_soak, 1.0 - smoothstep(1.2, 5.0, q)); w_rim = max(w_rim, 1.0 - smoothstep(1.0, 1.35, q));
		if (!FRONT_FACING) { w_in = max(w_in, 0.8); w_soak = 1.0; }
	}
#endif

	// ---- fibre pattern (a, b, s)
	vec3 P = v_fib.xyz; P.xy += seed * 0.731 + vec2(0.0, 0.37);
	float fw = length(fwidth(v_fib.xy)) + 1e-6;
	vec4 big = mn(P * vec3(34.0, 34.0, 21.0));
	P.xy += (1.0 - 0.6 * seize) * (0.0009 * big.yz + 0.00016 * sin(P.z * 190.0 + big.x * 17.0 + vec2(0.0, 2.0)));
	vec4 mac = mn(P * vec3(105.0, 105.0, 11.0) + 5.0);
	// each scale fades out before it gets finer than the pixels
	float l1 = 1.0 - smoothstep(0.16, 0.5, fw * 310.0); float lc1 = 1.0 - smoothstep(0.07, 0.3, fw * 310.0);
	float l2 = 1.0 - smoothstep(0.15, 0.45, fw * 760.0); float l3 = 1.0 - smoothstep(0.15, 0.45, fw * 2300.0);
	vec4 cl = vec4(0.45, 0.0, 0.0, 0.5); if (l1 > 0.0) { cl = bundles(P.xy * 310.0, P.z * 19.0); }
	vec4 f2 = vec4(0.5, 0.0, 0.0, 0.0); if (l2 > 0.0) { f2 = mn(P * vec3(760.0, 760.0, 26.0)); }
	vec4 f3 = vec4(0.5, 0.0, 0.0, 0.0); if (l3 > 0.0) { f3 = mn(P * vec3(2300.0, 2300.0, 95.0)); }
	float bx = min(cl.x / 0.62, 1.0); float pil = bx * (2.0 - bx);
	float gv = 0.25 + 0.75 * smoothstep(0.3, 0.7, mac.x * 0.5 + big.x * 0.5);
	float cr = (1.0 - smoothstep(0.0, 0.26, cl.x)) * gv * lc1;
	float b2 = 2.0 * f2.x - 1.0; float bs = b2 < 0.0 ? -1.0 : 1.0; b2 = abs(b2);
	// tendon runs into the belly in fingers along the fibres
	float edge = mask + (mac.x - 0.5) * 0.5 * smoothstep(0.0, 0.15, mask) + ((f2.x - 0.5) * 0.35 * l2 + (cl.w - 0.5) * 0.35 * l1) * smoothstep(0.02, 0.3, mask);
	float ten = smoothstep(0.36, 0.62, edge); float bel = 1.0 - ten;
	float film = smoothstep(0.56, 0.86, mn(P * vec3(58.0, 58.0, 15.0) + 31.0).x + 0.3 * mask + 0.22 * (b2 - 0.6) * l2) * bel * (1.0 - w_soak);

	// ---- colour
	float tex = mix(0.62, mix(1.0 - 0.42 * gv, 1.0, pil) * mix(0.62, 1.0, mix(0.6, b2, l2)) * mix(1.0, 0.72 + 0.56 * f3.x, l3), l1);
	vec3 alb = mix(meat_dark, meat_light, smoothstep(0.25, 1.0, tex));
	alb = mix(alb, alb * vec3(0.86, 1.75, 1.5), smoothstep(0.3, 0.75, mac.x) * 0.75);
	alb *= (0.8 + 0.4 * mix(0.5, cl.w, l1)) * (0.78 + 0.44 * big.x);
	alb = mix(alb, alb * vec3(0.72, 1.35, 1.05), fract(seed * 7.3) * 0.8);
	alb = mix(alb, vec3(0.045, 0.0016, 0.004), cr * l1 * 0.6);
	float str = smoothstep(0.22, 0.78, mac.x); alb *= 0.74 + 0.42 * str;
	float peri = max(l2 * smoothstep(0.70, 0.92, f2.x) * smoothstep(0.35, 0.7, mac.x), 0.6 * lc1 * smoothstep(0.62, 0.8, cl.w) * smoothstep(0.03, 0.12, cl.x) * (1.0 - smoothstep(0.12, 0.3, cl.x)));
	alb = mix(alb, vec3(0.46, 0.23, 0.17), peri * 0.38);
	float fat = l2 * (1.0 - smoothstep(0.05, 0.3, cl.x)) * smoothstep(0.7, 0.86, big.x) * smoothstep(0.5, 0.72, f2.x) * bel;
	alb = mix(alb, vec3(0.66, 0.44, 0.2), fat * 0.5);
	if (lc1 > 0.0) {   // a few fine vessels
		vec4 vn = mn(P * vec3(62.0, 62.0, 17.0) + 77.0); vec3 vg = vn.yzw * vec3(62.0, 62.0, 17.0);
		float ves = (1.0 - smoothstep(0.0002, 0.00055, abs(vn.x - 0.5) / (length(vg) + 8.0))) * smoothstep(0.56, 0.66, mac.x * 0.35 + big.x * 0.65) * smoothstep(1.2, 3.5, length(vg.xy) / (abs(vg.z) + 1.0)) * lc1 * bel;
		alb = mix(alb, vec3(0.09, 0.002, 0.012), ves * 0.8);
	}
	alb = mix(alb, vec3(0.36, 0.17, 0.17), film * (0.08 + 0.16 * b2));
	vec3 hot = act < 0.5 ? mix(vec3(0.2, 0.02, 0.02), vec3(0.92, 0.12, 0.03), act * 2.0) : mix(vec3(0.92, 0.12, 0.03), vec3(1.0, 0.56, 0.09), act * 2.0 - 1.0);
	alb = mix(alb, hot * mix(vec3(0.5, 0.12, 0.07), vec3(1.1), smoothstep(0.42, 0.95, tex)) * mix(vec3(0.74, 0.42, 0.34), vec3(1.05), mix(str, 1.0, 0.25)) * (1.0 - 0.6 * cr), smoothstep(0.02, 0.45, act) * 0.92);
	float lm = clamp(alb.r * 3.6, 0.0, 1.0);
	alb = mix(alb, mix(vec3(0.035, 0.004, 0.03), mix(vec3(0.13, 0.045, 0.22), vec3(0.36, 0.27, 0.46), smoothstep(0.45, 0.95, b2) * l2), lm) * (0.7 + 0.45 * str), seize * 0.86);
	vec3 tc = mix(tendon_dark, tendon_light, smoothstep(0.15, 0.8, b2 * 0.55 + mac.x * 0.45)); tc *= 0.86 + 0.2 * f3.x;
	tc = mix(tc, vec3(0.62, 0.25, 0.19), (1.0 - smoothstep(0.55, 0.95, edge)) * 0.55);
	alb = mix(alb, tc, ten);
	// blood soaked around the wound, torn pulp inside it
	vec3 blood = mix(vec3(0.16, 0.0025, 0.003), vec3(0.030, 0.0016, 0.0018), wound_age);
	alb = mix(alb, mix(alb * vec3(0.55, 0.12, 0.12), blood, 0.65), w_soak * 0.85);
	vec3 pulp = mix(blood * 0.45, mix(vec3(0.33, 0.022, 0.018), vec3(0.50, 0.22, 0.15), smoothstep(0.55, 0.85, f2.x) * l2), smoothstep(0.35, 1.0, tex) * (1.0 - 0.75 * w_core)) * mix(1.0, 0.45, wound_age);
	alb = mix(alb, pulp, w_in);
	alb = mix(alb, mix(vec3(0.52, 0.17, 0.12), vec3(0.20, 0.05, 0.035), wound_age) * (0.45 + 0.75 * f2.x), w_rim * 0.75);   // pale torn fibre ends
	alb *= mix(vec3(1.0), vec3(0.16, 0.05, 0.05), w_core);
	alb *= mix(vec3(0.2, 0.045, 0.05), vec3(1.0), mix(cav, 1.0, 0.25 * ten)) * shade * (FRONT_FACING ? 1.0 : 0.4);

	// ---- relief: gradient of a height in metres, in (a, b, s)
	float pool = clamp(cr * l1 * 0.8 + (1.0 - cav) * 0.5 + smoothstep(0.55, 0.8, big.x) * 0.7 + w_soak * (1.0 - wound_age), 0.0, 1.0) * wet;
	float hk = (1.0 + 0.5 * act + 0.7 * seize + 1.2 * w_in) * (1.0 - 0.55 * film);
	vec3 g_big = mac.yzw * vec3(105.0, 105.0, 11.0) * 0.00125;
	vec3 g_bun = l1 * bel * hk * vec3(cl.yz * (2.0 * (1.0 - bx) / 0.62 * step(cl.x, 0.62) * 310.0 * 0.00034), 0.0);
	vec3 g_fin = l2 * hk * bs * 2.0 * f2.yzw * vec3(760.0, 760.0, 26.0);
	vec3 g1 = g_big * (1.0 - 0.5 * ten) + g_bun + g_fin * mix(0.000085, 0.00011, ten) + l3 * f3.yzw * vec3(2300.0, 2300.0, 95.0) * 0.00003;
	vec3 g2 = (g_big + 0.55 * g_bun + 0.3 * g_fin * 0.00009) * (1.0 - 0.35 * pool);
	vec3 T = unit(v_along.xyz - smooth_n * dot(v_along.xyz, smooth_n), unit(cross(smooth_n, vec3(0.3, 0.9, 0.3)), vec3(1.0, 0.0, 0.0))); vec3 B = unit(v_across, cross(smooth_n, T));
	vec2 dens = vec2(v_along.w, v_rest.w);
	vec3 dent = v_turn * w_grad;
	vec3 s1 = (B * dot(g1.xy, dens) + T * g1.z) * relief + dent; s1 -= smooth_n * dot(s1, smooth_n);
	vec3 s2 = (B * dot(g2.xy, dens) + T * g2.z) * relief + dent; s2 -= smooth_n * dot(s2, smooth_n);
	vec3 bump_n = unit(smooth_n - s1, smooth_n); f_film_n = unit(smooth_n - s2, smooth_n);

	float base_rough = clamp(mix(mix(0.62, 0.40, wet), mix(0.5, 0.36, wet), ten) + (b2 - 0.5) * 0.12 - 0.08 * film + (1.0 - l1) * 0.05 + 0.2 * w_in * wound_age, 0.2, 1.0);
	float film_amt = wet * mix(mix(0.22, 1.0, smoothstep(0.34, 0.6, big.x * 0.7 + mac.x * 0.3 + 0.15 * film)), 0.5, ten) * mix(0.35, 1.0, cav);
	film_amt = mix(film_amt, 1.0 - 0.7 * wound_age, max(w_in, w_soak));
	// widen the film where its normal changes faster than the pixels, to stop sparkle
	vec3 dn = fwidth(f_film_n); float film_rough = clamp(mix(0.21, 0.075, pool) + 0.10 * ten + 0.35 * max(dn.x, max(dn.y, dn.z)), 0.07, 1.0);
	float open = mix(0.12, 1.0, cav) * (1.0 - 0.6 * w_core);
	f_a = vec4(base_rough, film_amt, film_rough, ten); f_b = vec2(open, seize * bel);

	ALBEDO = alb;
	NORMAL = unit(mix(bump_n, f_film_n, film_amt * 0.7), smooth_n);   // used for reflections of the surroundings; light() uses both
	METALLIC = 0.0;
	ROUGHNESS = mix(base_rough, max(film_rough, 0.12), film_amt * 0.85);
	SPECULAR = mix(0.12, 0.5, film_amt) * open;
	ANISOTROPY = 0.45;
	AO = mix(0.3, 1.0, ao) * (1.0 - 0.6 * w_core);
	AO_LIGHT_AFFECT = 0.0;

	float nv = clamp(dot(smooth_n, VIEW), 0.0, 1.0); float fr = pow(1.0 - nv, 3.0);
	vec3 em = alb * smoothstep(0.25, 1.0, act) * bel * (1.0 - w_in) * 0.42;
	em += selected * (vec3(1.0, 0.42, 0.10) * (0.055 + 0.75 * pow(1.0 - nv, 2.5)) * mix(0.4, 1.0, cav) + alb * 0.45);
	em += seize * bel * vec3(0.16, 0.13, 0.42) * (0.03 + 0.4 * fr) * 0.5;
	vec3 H = normalize(normalize(vec3(-0.62, 0.42, 0.66)) + VIEW); float cn = max(dot(f_film_n, H), 0.0); float a2 = pow(film_rough, 4.0) + 2e-5; float q2 = cn * cn * (a2 - 1.0) + 1.0;
	EMISSION = em * glow + vec3(1.0, 0.95, 0.86) * viewer_glint * film_amt * open * min(a2 / (q2 * q2), 80.0) * 0.05;
#ifdef SEVER   // the inside of a cut muscle, seen through its open end, reads as solid wet meat
	if (sev < 0.05 && !FRONT_FACING) { ALBEDO = mix(vec3(0.16, 0.004, 0.005), vec3(0.34, 0.03, 0.022), mn(vec3(v_fib.xy * 900.0, 2.0)).x); ROUGHNESS = 0.22; NORMAL = normalize(VIEW + 0.35 * (vec3(mn(v_rest.xyz * 400.0).x) - 0.5)); EMISSION = vec3(0.0); }
	else if (sev < 0.03) { ALBEDO = mix(vec3(0.10, 0.003, 0.004), ALBEDO, smoothstep(0.004, 0.03, sev)); }
#endif
}

// LIGHT_COLOR already carries a factor of pi. DIFFUSE_LIGHT is multiplied by ALBEDO afterwards.
void light() {
	vec3 d_was = DIFFUSE_LIGHT; vec3 s_was = SPECULAR_LIGHT;
	vec3 lc = LIGHT_COLOR * ATTENUATION; vec3 S = unit(NORMAL, VIEW); vec3 F_N = unit(f_film_n, S);
	vec3 B = unit(v_across, vec3(1.0, 0.0, 0.0)); vec3 T = unit(v_along.xyz, vec3(0.0, 1.0, 0.0));
	float rough = f_a.x; float film_amt = f_a.y; float film_rough = f_a.z; float ten = f_a.w; float open = f_b.x;
	float nl = max(dot(S, LIGHT), 0.0); float nv = clamp(dot(S, VIEW), 0.0, 1.0);
	vec3 H = normalize(LIGHT + VIEW); float lh = max(dot(LIGHT, H), 0.0); float fre = pow(1.0 - lh, 5.0);
	// body light, with red carried past the shadow edge
	float wide = max(dot(F_N, LIGHT) + 0.5, 0.0) / 1.5; float d0 = max(dot(F_N, LIGHT), 0.0);
	vec3 bleed = mix(mix(vec3(1.0, 0.13, 0.07), vec3(0.9, 0.55, 0.33), ten), vec3(0.62, 0.25, 0.8), f_b.y);
	DIFFUSE_LIGHT += lc / PI * (nl * mix(0.5, 1.0, open) + (wide * wide - d0 * d0 * 0.55) * bleed * 0.42 * mix(0.35, 1.0, open));
	// meat highlight, stretched across the fibres
	{
		float at = max(0.07, rough * 0.42); float ab = rough * 1.25; float th = dot(T, H); float bh = dot(B, H); float nh = max(dot(S, H), 0.0);
		float q = th * th / (at * at) + bh * bh / (ab * ab) + nh * nh; float D = min(1.0 / (at * ab * q * q), 60.0);
		vec3 tint = mix(vec3(1.0, 0.62, 0.55), vec3(1.0, 0.95, 0.85), ten);
		SPECULAR_LIGHT += lc / PI * tint * D * (0.04 + 0.9 * fre) * 0.25 * nl / max(mix(nl, nv, 0.5), 0.18) * open * mix(0.55, 0.8, ten) * SPECULAR_AMOUNT;
	}
	// wet film: a second, sharper highlight on its own smoother surface
	{
		float a = film_rough * film_rough; float a2 = a * a; float fl = max(dot(F_N, LIGHT), 0.0); float fv = clamp(dot(F_N, VIEW), 0.0, 1.0); float nh = max(dot(F_N, H), 0.0);
		float q = nh * nh * (a2 - 1.0) + 1.0; float D = a2 / (q * q);
		float vis = 0.5 / max(fl * sqrt(a2 + (1.0 - a2) * fv * fv) + fv * sqrt(a2 + (1.0 - a2) * fl * fl), 0.02);
		SPECULAR_LIGHT += lc / PI * film_amt * open * min(D, 400.0) * vis * (0.04 + 0.96 * fre) * fl * SPECULAR_AMOUNT;
	}
	if (any(isnan(SPECULAR_LIGHT)) || any(isnan(DIFFUSE_LIGHT)) || any(isinf(SPECULAR_LIGHT))) { DIFFUSE_LIGHT = d_was; SPECULAR_LIGHT = s_was; }   // one bad pixel on a folded muscle would bloom into a white flare
}
