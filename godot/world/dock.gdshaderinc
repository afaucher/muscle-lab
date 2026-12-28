// Shared by the dockyard surfaces. UV is in metres; see kit.gd for what the vertices carry.
uniform sampler2D tex : repeat_enable, filter_linear_mipmap_anisotropic;   // r clouds, g grain, b cracks, a pits
varying vec3 wp; varying vec3 lp; varying vec3 hs; varying vec3 wn; varying float seed; varying float kind;
#define CARRY wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; wn = mat3(MODEL_MATRIX) * NORMAL; lp = CUSTOM0.xyz; seed = CUSTOM0.w; hs = CUSTOM1.xyz; kind = CUSTOM1.w;
// distance to the nearest edge of the box this face belongs to, along the face
float edge_dist() {
	vec3 d = hs - abs(lp); float a = min(d.x, min(d.y, d.z)); float c = max(d.x, max(d.y, d.z)); return d.x + d.y + d.z - a - c; }
float band(float x, float period, float duty) { float f = fwidth(x) / period + 0.001; float t = abs(fract(x / period) - 0.5) * 2.0; return smoothstep(1.0 - duty - f, 1.0 - duty + f, t); }
vec3 bump(vec3 n, vec3 t, vec3 b, float h, float hu, float hv, float e, float k) { return normalize(n - (t * (hu - h) + b * (hv - h)) * k / e); }

// The bevel of a box runs between two faces that lay their picture out differently: taken from the corners it is pulled into streaks. So each point is laid out like the face it is nearest to.
vec2 face_uv(vec2 uv) {
	if (min(hs.x, min(hs.y, hs.z)) < 0.03) return uv;
	vec3 d = hs - abs(lp); if (min(d.x, min(d.y, d.z)) > 0.02) return uv; vec3 p = vec3(lp.x, wp.y, lp.z);
	return d.x < d.y && d.x < d.z ? p.zy : d.y < d.z ? p.xz : p.xy; }
