shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// A real eyeball with no lids to hide behind. The mesh is a unit sphere sitting still in the socket (+Z looks out of the face);
// `gaze` turns the eye inside it, so shading from the socket stays put while the iris moves.
instance uniform vec4 gaze = vec4(0.0, 0.0, 0.0, 1.0);   // quaternion
instance uniform float pupil : hint_range(0.0, 1.0) = 0.4;
instance uniform float blood : hint_range(0.0, 1.0) = 0.35; // bloodshot
instance uniform float inner = 0.0;                      // which way the nose is: +1 or -1
instance uniform float life : hint_range(0.0, 1.0) = 1.0;   // 0 = dead: dry and clouded
uniform float ball = 0.012;                              // radius, metres
uniform vec3 iris_out : source_color = vec3(0.26, 0.31, 0.24);
uniform vec3 iris_in : source_color = vec3(0.56, 0.58, 0.40);
const float LIMBUS = 0.50;    // angle from the pupil to where the white starts, radians
varying vec3 e;               // eye space, unit ball
varying vec3 sock;            // socket space, unit ball
varying vec3 vdir;            // surface to viewer, eye space
varying flat mat3 e2v;        // eye space to view space
vec3 qr(vec4 q, vec3 v) { return v + 2.0 * cross(q.xyz, cross(q.xyz, v) + q.w * v); }
float bulge(float a) { float x = clamp(1.0 - a * a / (LIMBUS * LIMBUS * 1.1), 0.0, 1.0); return 1.0 + 0.105 * x * x * (1.5 - 0.5 * x); }
float h2(vec2 p) { vec3 q = fract(vec3(p.xyx) * vec3(0.1031, 0.103, 0.0973)); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
float n2(vec2 p) { vec2 i = floor(p), f = p - i; f = f * f * (3.0 - 2.0 * f); return mix(mix(h2(i), h2(i + vec2(1, 0)), f.x), mix(h2(i + vec2(0, 1)), h2(i + vec2(1, 1)), f.x), f.y); }
float f2(vec2 p) { return 0.55 * n2(p) + 0.3 * n2(p * 2.1 + 7.0) + 0.15 * n2(p * 4.3 + 3.0); }
// noise round a circle without a seam
float nring(float t, float cells, float y) { float x = (t / TAU + 0.5) * cells; float i = floor(x), f = x - i; f = f * f * (3.0 - 2.0 * f); float j = floor(y), g = y - j; g = g * g * (3.0 - 2.0 * g); float a = mod(i, cells), b = mod(i + 1.0, cells);
	return mix(mix(h2(vec2(a, j)), h2(vec2(b, j)), f), mix(h2(vec2(a, j + 1.0)), h2(vec2(b, j + 1.0)), f), g); }
void vertex() {
	vec3 d = normalize(VERTEX); e = d; float a = acos(clamp(d.z, -1.0, 1.0)); vec3 p = d * bulge(a); sock = qr(gaze, p); VERTEX = sock * ball; NORMAL = normalize(sock);
	vec4 iq = vec4(-gaze.xyz, gaze.w); vec3 cam = (inverse(MODELVIEW_MATRIX) * vec4(0.0, 0.0, 0.0, 1.0)).xyz; vdir = qr(iq, cam - VERTEX);
	mat3 r = mat3(qr(gaze, vec3(1, 0, 0)), qr(gaze, vec3(0, 1, 0)), qr(gaze, vec3(0, 0, 1))); e2v = MODELVIEW_NORMAL_MATRIX * r;
}
void fragment() {
	vec3 d = normalize(e); float a = acos(clamp(d.z, -1.0, 1.0)); float t = atan(d.y, d.x); vec3 v = normalize(vdir);
	// surface slope of the cornea bulge, worked out here so the highlight stays sharp
	float da = (bulge(a + 0.01) - bulge(a - 0.01)) / 0.02; vec3 ea = a > 0.001 ? normalize(vec3(d.xy / max(sin(a), 0.001) * cos(a), -sin(a))) : vec3(1, 0, 0); vec3 ne = normalize(d * bulge(a) - ea * da);
	float px = fwidth(a) + 1e-4; float clear = 1.0 - smoothstep(LIMBUS - 0.035, LIMBUS + 0.05, a);

	// ---- white of the eye
	float yel = f2(d.xy * 3.0 + 4.0); vec3 white = mix(vec3(0.80, 0.77, 0.71), vec3(0.70, 0.60, 0.44), yel * 0.6); white = mix(white, vec3(0.72, 0.34, 0.27), smoothstep(0.85, 1.55, a) * 0.6); float corner = smoothstep(0.42, 0.78, sock.x * inner - 0.35 * abs(sock.y + 0.08)); white = mix(white, vec3(0.62, 0.15, 0.13), corner * 0.85);   // raw pink towards the nose
	float edge = smoothstep(LIMBUS + 0.03, 1.25, a); float vein = 0.0;
	for (int k = 0; k < 3; k++) { float fk = float(k); float wob = (n2(vec2(a * (4.5 + fk * 2.5) + fk * 13.0, fk * 5.0 + floor(t * 0.5))) - 0.5) * (0.5 + 0.35 * fk) + (n2(vec2(a * 12.0, fk + 3.0)) - 0.5) * 0.12; float tt = t + wob;
		float cells = 15.0 + fk * 13.0; float x = (tt / TAU + 0.5) * cells; float id = mod(floor(x), cells); float off = fract(x) - 0.5 - (h2(vec2(id, fk)) - 0.5) * 0.5; float reach = LIMBUS + 0.04 + 0.42 * h2(vec2(id, fk + 9.0)) * (1.2 - blood * 0.75);
		float w = (0.07 + 0.13 * smoothstep(reach, 1.4, a)) / (1.0 + fk * 0.5) * (0.6 + blood); float fw = max(w, px * cells * 0.35 / max(sin(a), 0.2)); vein = max(vein, (1.0 - smoothstep(fw * 0.35, fw, abs(off))) * smoothstep(reach, reach + 0.12, a) * step(0.25 - 0.25 * blood, h2(vec2(id, fk + 21.0))) * min(1.0, w / fw * 1.6) * (1.0 - fk * 0.2)); }
	white = mix(white, vec3(0.50, 0.085, 0.06), blood * (0.16 + 0.85 * edge * f2(d.xy * 6.0 + 1.0))); white = mix(white, vec3(0.36, 0.012, 0.014), clamp(vein, 0.0, 1.0) * (0.62 + 0.38 * blood));

	// ---- iris, seen through the cornea: bend the view ray and find where it lands on a dished disc further in
	vec3 surf = d * bulge(a); vec3 rf = refract(-v, ne, 1.0 / 1.336); if (dot(rf, rf) < 0.01) { rf = -v; } float disc = cos(LIMBUS) - 0.03; float hit = (disc - surf.z) / min(rf.z, -0.05); vec2 q = (surf + rf * hit).xy / sin(LIMBUS); float r = length(q); float dish = (1.0 - r) * 0.09; q += rf.xy / max(-rf.z, 0.2) * dish; r = length(q); float ti = atan(q.y, q.x);
	float pr = mix(0.17, 0.72, pupil); float rr = clamp((r - pr) / (1.0 - pr), 0.0, 1.0); // fibres squash as the pupil opens
	float fade = 1.0 - smoothstep(0.006, 0.03, px); float fib = mix(0.5, nring(ti + 0.10 * sin(rr * 9.0 + nring(ti, 24.0, 1.0) * 6.0), 150.0, rr * 2.5), fade); float fib2 = nring(ti + 0.05 * sin(rr * 14.0), 58.0, rr * 1.6 + 9.0); float coll = 0.30 + 0.06 * (nring(ti, 30.0, 4.0) - 0.5);
	vec3 ir = mix(iris_in, iris_out, smoothstep(0.0, 0.85, rr + (fib2 - 0.5) * 0.45)); ir *= 0.55 + 0.7 * fib * fib + 0.4 * fib2; ir *= 1.0 + 0.7 * exp(-pow((rr - coll) / 0.06, 2.0)); ir *= 1.0 - 0.6 * smoothstep(0.55, 0.8, nring(ti, 11.0, rr * 3.0 + 2.0)) * smoothstep(0.35, 0.6, rr); // pits
	ir *= 1.0 - 0.88 * smoothstep(0.74, 1.02, r); float edge_p = smoothstep(pr - 0.02 - px, pr + 0.035 + px, r); ir = mix(vec3(0.0015), ir, edge_p);
	ir *= 1.0 - 0.35 * smoothstep(0.2, 0.9, q.y); // shaded by the brow
	vec3 col = mix(white, ir, clear); col = mix(col, vec3(0.30, 0.29, 0.27), clear * (1.0 - life) * 0.6); // clouds over
	// ---- shadow and red wet flesh where the ball meets the socket
	float open = length((sock.xy - vec2(0.0, -0.02)) * vec2(0.95, 1.12)); float occ = 1.0 - smoothstep(0.62, 1.0, open); occ *= 1.0 - 0.4 * smoothstep(0.05, 0.55, sock.y); col *= mix(vec3(0.16, 0.035, 0.03), vec3(1.0), occ);

	ALBEDO = col; NORMAL = normalize(e2v * ne); float wet = 0.35 + 0.65 * life; ROUGHNESS = mix(0.42, mix(0.11, 0.045, clear), wet); SPECULAR = 0.55 * mix(0.35, 1.0, occ); AO = mix(0.35, 1.0, occ); AO_LIGHT_AFFECT = 0.5;
	// light gathers on the far side of the iris, which is what makes an eye look alive; keep it subtle
	EMISSION = ir * clear * edge_p * (0.10 + 0.16 * smoothstep(0.3, -0.7, q.y) + 0.5 * smoothstep(0.05, 0.25, px)) * life * occ;
	BACKLIGHT = vec3(0.25, 0.06, 0.03) * (1.0 - clear);
}
