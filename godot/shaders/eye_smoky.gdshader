shader_type spatial;
render_mode specular_schlick_ggx;
// A black glass ball with ink turning over inside it and an ember at its centre.
instance uniform vec4 gaze = vec4(0.0, 0.0, 0.0, 1.0);   // the ember leans the way it is looking
instance uniform float ember : hint_range(0.0, 5.0) = 0.3;
instance uniform float life : hint_range(0.0, 1.0) = 1.0;
instance uniform float swirl = 0.0;                      // its own clock, so slow motion and freeze reach it
uniform float ball = 0.0125;
varying vec3 o; varying vec3 cam;
vec3 qr(vec4 q, vec3 v) { return v + 2.0 * cross(q.xyz, cross(q.xyz, v) + q.w * v); }
float h3(vec3 p) { p = fract(p * 0.1031); p += dot(p, p.zyx + 31.32); return fract((p.x + p.y) * p.z); }
float n3(vec3 x) { vec3 i = floor(x), f = x - i; f = f * f * (3.0 - 2.0 * f); return mix(mix(mix(h3(i), h3(i + vec3(1, 0, 0)), f.x), mix(h3(i + vec3(0, 1, 0)), h3(i + vec3(1, 1, 0)), f.x), f.y), mix(mix(h3(i + vec3(0, 0, 1)), h3(i + vec3(1, 0, 1)), f.x), mix(h3(i + vec3(0, 1, 1)), h3(i + vec3(1, 1, 1)), f.x), f.y), f.z); }
void vertex() { o = normalize(VERTEX); VERTEX = o * ball; NORMAL = o; cam = (inverse(MODELVIEW_MATRIX) * vec4(0.0, 0.0, 0.0, 1.0)).xyz / ball; }
void fragment() {
	vec3 p = normalize(o); vec3 v = normalize(p - cam); vec3 rd = refract(v, p, 1.0 / 1.35); vec3 heart = qr(gaze, vec3(0.0, 0.0, 0.42)); float through = -2.0 * dot(p, rd);
	vec3 glow = vec3(0.0); float ink = 0.0; float left = 1.0; const int N = 8; float dt = through / float(N); vec3 q = p + rd * dt * 0.5;
	for (int i = 0; i < N; i++) {
		float tw = swirl * 0.5 + 2.4 * (1.0 - length(q)); float c = cos(tw), s = sin(tw); vec3 w = vec3(c * q.x + s * q.y, -s * q.x + c * q.y, q.z);
		float n = 0.65 * n3(w * 2.6 + vec3(0.0, -swirl * 0.35, swirl * 0.15)) + 0.35 * n3(w * 6.3 + 5.0 - swirl * 0.25); float d = smoothstep(0.46, 0.72, n);
		float near = length(q - heart); float core = exp(-near * near * 34.0), halo = exp(-near * near * 7.0); vec3 hot = mix(vec3(0.80, 0.030, 0.002), vec3(1.0, 0.24, 0.02), core);
		glow += left * hot * (core * 1.6 + halo * d * 0.30) * ember * dt; ink += left * d * dt * 0.55; left *= 1.0 - clamp(d * dt * 1.7, 0.0, 0.95); q += rd * dt;
	}
	float f = 1.0 - clamp(dot(-v, p), 0.0, 1.0); float sock = smoothstep(0.92, 0.45, length(p.xy));
	ALBEDO = vec3(0.002, 0.0018, 0.002) + vec3(0.016, 0.014, 0.017) * ink * life; EMISSION = glow * 2.6 * life + vec3(0.020, 0.021, 0.027) * ink * (1.0 - f) * life;
	ROUGHNESS = mix(0.5, 0.06, life); SPECULAR = 0.6 * mix(0.4, 1.0, sock); AO = mix(0.4, 1.0, sock); AO_LIGHT_AFFECT = 0.5;
}
