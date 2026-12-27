// How the jaw takes the face with it. Everything is worked out from where a point is at rest, then turned with the head.
//   w  how far this point follows the jaw: 0 skull, 1 jawbone          (muscles: COLOR.b, bones: CUSTOM0.w)
//   l  how far it is part of the lips                                   (muscles: 1 - COLOR.a)
//   j = angle open in radians (below 0: clenched), slide forward, shift sideways (metres), snarl 0..1
const vec3 HINGE = vec3(0.0, 1.5735, 0.0069);   // middle of the line through the two jaw joints

vec3 jaw_shift(vec3 p, float w, float l, vec4 j) {   // how far a point moves, in rest space
	float a = max(j.x, 0.0) * w; float c = cos(a), s = sin(a); vec3 q = p - HINGE;
	vec3 d = vec3(0.0, q.y * c - q.z * s, q.y * s + q.z * c) - vec3(0.0, q.yz) + w * vec3(j.z, -0.35 * j.y, j.y);
	if (l > 0.0) {
		float mid = 4.0 * w * (1.0 - w), up = 1.0 - 2.0 * w; float peak = 0.45 + 0.55 * smoothstep(0.002, 0.016, abs(p.x));   // corners go out and back, the upper lip lifts most over the canines
		d += l * vec3(sign(p.x) * (0.009 * j.w - 0.003 * clamp(j.x / 0.6, 0.0, 1.0)) * mid, j.w * up * (up > 0.0 ? 0.0085 * peak : 0.0070), j.w * (0.0015 - 0.010 * mid));
	}
	return d;
}
vec3 jaw_spin(vec3 v, vec3 x, float a) { float c = cos(a), s = sin(a); return v * c + cross(x, v) * s + x * dot(x, v) * (1.0 - c); }

// for the skinned meshes: hx, hy, hz are the rows of rest space -> skeleton space for the head
void jaw_move(inout vec3 v, inout vec3 n, inout vec3 t, vec3 rest, float w, float l, vec4 j, vec4 hx, vec4 hy, vec4 hz) {
	vec3 d = jaw_shift(rest, w, l, j); vec3 x = normalize(vec3(hx.x, hy.x, hz.x)); float a = max(j.x, 0.0) * w;
	v += vec3(dot(hx.xyz, d), dot(hy.xyz, d), dot(hz.xyz, d)); n = jaw_spin(n, x, a); t = jaw_spin(t, x, a);
	v += n * max(-j.x, 0.0) * 0.045 * 4.0 * w * (1.0 - w) * (1.0 - l);   // the chewing muscles swell when it clenches
}
