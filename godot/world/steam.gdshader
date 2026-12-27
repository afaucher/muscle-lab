shader_type spatial;
render_mode unshaded, depth_draw_never, cull_disabled, shadows_disabled;
// Steam from a leak. The shape is not a soft blob with noise on it: the noise decides where there is steam at all, so the edges are curls and rags and there are holes in it.
// INSTANCE_CUSTOM: seed, speed, half width at the top as a share of the quad. The lamp shines through: thin edges towards it glow, thick middles away from it go grey.
uniform sampler2D tex : repeat_enable, filter_linear_mipmap; uniform sampler2D depth : hint_depth_texture, filter_nearest;
uniform vec3 lamp = vec3(0.0, 3.0, 0.0); uniform vec3 lit = vec3(1.0); uniform vec3 dim = vec3(0.075, 0.09, 0.10); uniform float glow = 0.62;
varying float sd; varying float pace; varying float spread; varying vec2 side; varying float near_lamp; varying vec2 metres;
void vertex() {
	sd = INSTANCE_CUSTOM.x; pace = INSTANCE_CUSTOM.y; spread = INSTANCE_CUSTOM.z; vec3 o = MODEL_MATRIX[3].xyz; vec3 f = CAMERA_POSITION_WORLD - o; f.y = 0.0; f = normalize(f); vec3 r = normalize(cross(vec3(0.0, 1.0, 0.0), f)); vec2 s = vec2(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz));
	metres = s; vec3 w = o + r * VERTEX.x * s.x + vec3(0.0, 1.0, 0.0) * VERTEX.y * s.y; VERTEX = (inverse(MODEL_MATRIX) * vec4(w, 1.0)).xyz; vec3 L = lamp - o; side = normalize(vec2(dot(L, r), L.y) + 1e-4); near_lamp = 1.0 / (1.0 + 0.12 * dot(L, L));
}
float fb(vec2 p) { return texture(tex, p).r * 0.60 + texture(tex, p * 2.07 + 0.31).r * 0.28 + texture(tex, p * 4.3 + 0.77).r * 0.12; }
float body(vec2 uv, float t, out float up) {
	float y = 1.0 - uv.y; up = y; float x = (uv.x - 0.5) * 2.0; vec2 m = vec2((uv.x - 0.5) * metres.x, y * metres.y);              // in metres, so the curls are round
	vec2 p = m * 0.115 + vec2(sd * 7.3, sd * 3.1 - t);                                                                         // it rises
	vec2 big = vec2(texture(tex, p * 0.8 + vec2(0.13, -t * 0.3)).r, texture(tex, p * 0.8 + vec2(0.57, -t * 0.25)).r) - 0.5;        // slow heavy rolls
	vec2 q = p + big * 0.16; vec2 small = vec2(texture(tex, q * 2.4 + 0.2).r, texture(tex, q * 2.4 + 0.6).r) - 0.5; q += small * 0.030 * smoothstep(0.0, 0.4, y);
	float n = fb(q * 1.35); float puff = 1.0 - abs(2.0 * texture(tex, q * 2.2 + 0.15).r - 1.0) * 1.9;                                  // round heads of cauliflower
	float wide = mix(0.05, spread * 2.0, pow(y, 0.7)); float r = (x + big.x * 1.6 * y) / wide; float shape = exp(-r * r * 0.8) * smoothstep(1.02, 0.35, y);
	float ragged = smoothstep(0.02, 0.45, y); return shape * mix(1.3, 0.95, ragged) + ((n - 0.52) * 2.6 + (puff - 0.45) * 0.38) * ragged * smoothstep(0.0, 0.3, shape) - 0.34;
}
void fragment() {
	float t = TIME * 0.05 * pace; float up; float d = body(UV, t, up); vec2 e = vec2(0.05, 0.05) / metres; float u2, u3;
	float d2 = body(UV + vec2(side.x, -side.y) * e, t, u2); float d3 = body(UV + vec2(side.x, -side.y) * e * 3.0, t, u3);          // towards the lamp: thinner there, near and further on?
	float a = smoothstep(0.0, mix(0.14, 0.62, up), d); float thick = smoothstep(0.05, 0.9, d); float open_ = clamp(0.5 + (d - d2) * 1.5 + (d - d3) * 0.8, 0.0, 1.0);
	float z = texture(depth, SCREEN_UV).r; vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, z, 1.0); float gap = VERTEX.z - v.z / v.w; float soft = clamp(gap / 0.4, 0.0, 1.0) * smoothstep(0.25, 1.2, -VERTEX.z);
	ALBEDO = mix(dim, lit * glow, open_ * (0.25 + 0.75 * near_lamp) * (1.0 - 0.35 * thick)); ALPHA = clamp(a * (0.22 + 0.62 * thick) * COLOR.a * soft, 0.0, 0.9);
}
