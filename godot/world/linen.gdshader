shader_type spatial;
render_mode cull_disabled;
// Sheets, pillows and mattresses nobody has changed. COLOR = the cloth, COLOR.a = how soaked in old blood. kind 7 = paper: forms and notes, printed
#include "dock.gdshaderinc"
float h1(vec2 p) { vec3 q = fract(vec3(p.xyx) * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
void vertex() { CARRY }
// Clouds without any small detail in them: cloth bends in long smooth lines.
float soft(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * f * (f * (f * 6.0 - 15.0) + 10.0); return mix(mix(h1(i), h1(i + vec2(1.0, 0.0)), f.x), mix(h1(i + vec2(0.0, 1.0)), h1(i + vec2(1.0, 1.0)), f.x), f.y); }
float ridge(float v, float wide) { float q = max(0.0, 1.0 - abs(v - 0.5) / wide); return q * q * (3.0 - 2.0 * q); }
// Creases: soft ridges that wander, long ones, and short ones across them, in metres.
float creases(vec2 u) { vec2 w = vec2(soft(u * 2.3), soft(u * 2.3 + 19.0)); return 0.011 * ridge(soft(u * vec2(2.2, 7.5) + w * 1.6), 0.20) + 0.006 * ridge(soft((u.yx + u * 0.5) * vec2(3.5, 11.0) + w.yx * 2.0 + 41.0), 0.16) + 0.004 * soft(u * 9.0); }
void fragment() {
	vec2 u = UV + vec2(seed * 5.1, seed * 3.3); vec4 A = texture(tex, u * 0.27), B = texture(tex, u * 0.9), C = texture(tex, u * 4.0); vec2 fw = fwidth(UV); float px = max(fw.x, fw.y);
	if (kind > 6.5) {      // a printed form: a heading, lines of type, a margin
		vec2 q = lp.xz / max(hs.xz, vec2(0.001)); float row = floor(q.y * 15.0); float far = 1.0 - smoothstep(0.002, 0.006, px); float in_x = step(abs(q.x), 0.78) * step(q.x, 0.78 - 0.9 * h1(vec2(row, seed * 91.0)) * step(0.6, h1(vec2(row + 5.0, seed * 37.0)))); float type = step(0.42, fract(q.y * 15.0)) * step(abs(q.y), 0.84) * in_x * step(0.28, h1(vec2(floor(q.x * 34.0), row + seed * 50.0)));
		vec3 sheet_ = COLOR.rgb * (0.86 + 0.2 * B.r); float stain = smoothstep(0.50, 0.53, A.r * 0.5 + B.r * 0.5) * (1.0 - smoothstep(0.53, 0.62, A.r * 0.5 + B.r * 0.5)); sheet_ = mix(sheet_, sheet_ * vec3(0.66, 0.50, 0.32), stain * 0.6 + 0.3 * COLOR.a); sheet_ = mix(sheet_, vec3(0.055, 0.06, 0.07), mix(0.25, 0.78, far) * type * step(0.5, abs(normalize(wn).y)));
		vec2 s = vec2(texture(tex, (u + vec2(0.01, 0.0)) * 0.9).r - B.r, texture(tex, (u + vec2(0.0, 0.01)) * 0.9).r - B.r) * 1.6; NORMAL = lean(NORMAL, TANGENT, BINORMAL, s); ALBEDO = sheet_; ROUGHNESS = 0.8; SPECULAR = 0.3;
	} else {
		float e = 0.005; float f0 = creases(u); vec2 s = vec2(creases(u + vec2(e, 0.0)) - f0, creases(u + vec2(0.0, e)) - f0) / e; s *= 0.9 * min(1.0, 0.9 / max(length(s), 0.001));
		vec2 thread = UV * 900.0; float near = 1.0 - smoothstep(0.0003, 0.0010, px); s += 0.22 * near * vec2(cos(thread.x * 6.2832 / 1.6), cos(thread.y * 6.2832 / 1.6));      // the weave, from close by
		vec3 col = COLOR.rgb * (0.80 + 0.28 * B.r) * (0.94 + 0.10 * C.g); float q = A.r * 0.65 + B.r * 0.35; float ring = smoothstep(0.545, 0.56, q) * (1.0 - smoothstep(0.56, 0.60, q)); float in_ = smoothstep(0.55, 0.62, q);
		col = mix(col, col * vec3(0.72, 0.58, 0.38), in_ * 0.55 + ring * 0.6); col *= 0.84 + 0.16 * smoothstep(0.001, 0.007, f0); float soak = smoothstep(1.06, 1.10, A.r * 0.55 + B.r * 0.2 + COLOR.a); col = mix(col, vec3(0.085, 0.010, 0.006) * (0.6 + 0.8 * C.r), soak * 0.9);
		NORMAL = lean(NORMAL, TANGENT, BINORMAL, s); ALBEDO = col; ROUGHNESS = mix(0.95, 0.45, soak); SPECULAR = 0.25; BACKLIGHT = col * 0.12;
	}
}
