shader_type spatial;
render_mode cull_disabled;
// A ward curtain on its rail: net at the top, cotton below. Light from behind comes through, so whoever stands between it and a lamp shows as a shadow. Bullets leave holes. `drawn`: 1 = across, small = pushed to one side.
uniform sampler2D tex : repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec3 cloth : source_color = vec3(0.62, 0.60, 0.50);
uniform vec2 size = vec2(2.7, 1.95); uniform float drawn = 1.0; uniform float stir = 0.0; uniform float seed = 0.0; uniform vec4 holes[24];      // x, y along the cloth from its middle, radius
const float NET = 0.36;      // how deep the net is
varying vec2 at; varying float fold;
float h1(vec2 p) { vec3 q = fract(vec3(p.xyx) * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
// How far the cloth stands off its line. It is gathered at the hooks (one every 15 cm) and the folds run together and drift on the way down.
float stand(float q, float hang) {
	float ph = q * 41.9 + (1.9 * sin(q * 1.9 + seed * 5.0) + 0.45 * sin(q * 2.7 + hang * 2.0 + seed * 2.0) * hang) * drawn; float deep = 0.5 + 0.5 * sin(q * 2.7 + seed * 3.0 + hang * 0.8);
	float s = sin(ph) * (1.0 - 0.55 * hang * drawn) + sin(ph * 0.5 + seed) * 0.85 * hang * drawn; return mix(0.085, 0.040, drawn) * (0.55 + 0.55 * hang) * (0.45 + 0.55 * deep) * s + 0.022 * hang * sin(q * 1.3 + seed * 4.0) * drawn; }
void vertex() {
	at = VERTEX.xy; float q = at.x + size.x * 0.5, hang = 0.5 - at.y / size.y; float open_ = max(drawn, 0.10);
	float sway = stir * hang * (0.16 * sin(q * 2.1 + TIME * 8.0) + 0.06 * sin(q * 5.0 - TIME * 13.0)); float z = stand(q, hang); fold = z / mix(0.085, 0.040, drawn); VERTEX = vec3(q * open_ - size.x * 0.5, at.y, z + sway);
	float dx = (stand(q + 0.004, hang) - z) / 0.004 / max(open_, 0.25), dy = (stand(q, hang - 0.01) - z) / (0.01 * size.y); NORMAL = normalize(vec3(-dx, -dy, 1.0)); TANGENT = normalize(vec3(1.0, 0.0, dx)); BINORMAL = normalize(cross(NORMAL, TANGENT));
}
// Clouds without any small detail in them: cloth bends in long smooth lines.
float soft(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * f * (f * (f * 6.0 - 15.0) + 10.0); return mix(mix(h1(i), h1(i + vec2(1.0, 0.0)), f.x), mix(h1(i + vec2(0.0, 1.0)), h1(i + vec2(1.0, 1.0)), f.x), f.y); }
float ridge(float v, float wide) { float q = max(0.0, 1.0 - abs(v - 0.5) / wide); return q * q * (3.0 - 2.0 * q); }
float creases(vec2 u) { vec2 w = vec2(soft(u * 2.0), soft(u * 2.0 + 19.0)); return 0.006 * ridge(soft(u * vec2(8.0, 1.6) + w * 1.5), 0.18) + 0.004 * ridge(soft(u * vec2(4.0, 9.0) + w.yx * 2.0 + 41.0), 0.14) + 0.003 * soft(u * 8.0); }
void fragment() {
	for (int i = 0; i < 24; i++) { vec4 h = holes[i]; if (h.z > 0.0 && length((at - h.xy) * vec2(1.0, 0.8)) < h.z * (0.8 + 0.5 * texture(tex, at * 9.0).g)) discard; }
	vec2 u = at + seed * 3.7; vec4 A = texture(tex, u * 0.23), B = texture(tex, u * vec2(0.9, 0.6)), C = texture(tex, u * 3.5); vec2 fw = fwidth(at); float px = max(fw.x, fw.y);
	float top = size.y * 0.5 - at.y; float net = step(0.045, top) * step(top, NET);      // the net: open squares close by, a grey veil from further off
	if (net > 0.5) { vec2 g = abs(fract(at / 0.009) - 0.5); float open_ = step(max(g.x, g.y), 0.36); float far = smoothstep(0.0012, 0.0030, px); if (mix(open_, mod(floor(FRAGCOORD.x) + floor(FRAGCOORD.y), 2.0), step(0.5, far)) > 0.5) discard; }
	float tear = A.g * 0.15 + texture(tex, vec2(u.x * 0.8, u.y * 0.14)).r + 0.05 * C.r; if (tear > 1.0 && at.y < size.y * 0.2) discard;
	float f0 = creases(u), e = 0.005; vec2 s = vec2(creases(u + vec2(e, 0.0)) - f0, creases(u + vec2(0.0, e)) - f0) / e * 0.6; float fold_ = abs(fract(at.y / 0.47 + 0.3) - 0.5) * 0.47; s.y += 0.16 * sign(fract(at.y / 0.47 + 0.3) - 0.5) * smoothstep(0.012, 0.0, fold_) * (1.0 - net);      // and the lines it was folded along
	float near = 1.0 - smoothstep(0.0003, 0.0010, px); s += 0.18 * near * vec2(cos(at.x * 3600.0), cos(at.y * 3600.0));
	float seam = max(smoothstep(0.003, 0.0, abs(top - NET - 0.012)), smoothstep(0.003, 0.0, abs(size.y - top - 0.05)));      // where net and cloth are sewn together, and the hem
	vec3 col = cloth * (0.86 + 0.20 * B.r) * (0.95 + 0.08 * C.g) * (1.0 - 0.35 * seam); col = mix(col, vec3(dot(cloth, vec3(0.33))) * 0.9, net); float deep_in = smoothstep(0.5, -0.9, fold) * (1.0 - net); col *= 1.0 - 0.38 * deep_in;
	float low = smoothstep(-0.28, -0.50, at.y / size.y + (B.r - 0.5) * 0.22); col = mix(col, col * vec3(0.50, 0.42, 0.30), low * 0.8);      // dirt wicks up from the floor
	float q = A.r * 0.7 + B.r * 0.3; col = mix(col, col * vec3(0.76, 0.64, 0.44), smoothstep(0.56, 0.66, q) * 0.40 + 0.35 * smoothstep(0.585, 0.60, q) * (1.0 - smoothstep(0.60, 0.65, q)));
	// blood: spatter thrown across one part of it, and the runs below
	float where_ = smoothstep(0.60, 0.72, texture(tex, vec2(seed * 0.37 + at.x * 0.12, at.y * 0.10 + 0.2)).r); vec2 cell = floor(u / 0.045); vec2 o = vec2(h1(cell), h1(cell + 7.0)) - 0.5; float big = pow(h1(cell + 3.0), 4.0) * 0.020; float d = length((fract(u / 0.045) - 0.5 - o * 0.5) * 0.045); float spot = smoothstep(big, big * 0.75, d) * step(0.35, h1(cell + 5.0));
	float smear = smoothstep(0.66, 0.70, texture(tex, u * vec2(1.1, 0.45) + 0.4).r * 0.8 + C.r * 0.15); float blood = max(spot, smear) * where_ * (1.0 - net); col = mix(col, vec3(0.095, 0.012, 0.008), blood * 0.88);
	NORMAL = normalize(NORMAL - TANGENT * s.x - BINORMAL * s.y); ALBEDO = col; ROUGHNESS = mix(0.95, 0.6, blood); SPECULAR = 0.15; AO = 1.0 - 0.45 * deep_in; AO_LIGHT_AFFECT = 0.4; BACKLIGHT = col * mix(1.15, 0.62, smoothstep(0.75, 0.0, abs(fold))) * vec3(1.0, 0.97, 0.88) * (1.0 - 0.7 * blood) * (1.0 - 0.3 * seam);
}
