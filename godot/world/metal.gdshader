shader_type spatial;
render_mode cull_disabled;
// Painted or bare steel. COLOR.rgb = paint, COLOR.a = how rusty. kind 0 = painted, 1 = bare/galvanised, 2 = paper, card and cloth
#include "dock.gdshaderinc"
void vertex() { CARRY }
void fragment() {
	vec2 u = UV + vec2(seed * 5.1, seed * 3.3); vec4 B = texture(tex, u * 0.55), C = texture(tex, u * 2.6);
	float e = 0.0025; vec4 Cu = texture(tex, (u + vec2(e, 0.0)) * 2.6), Cv = texture(tex, (u + vec2(0.0, e)) * 2.6);
	float ed = hs.x > 0.0 ? edge_dist() : 1.0; float run = texture(tex, vec2(u.x * 2.3, u.y * 0.12)).r;
	bool soft = kind > 1.5; bool bare = kind > 0.5 && !soft;
	float m = B.r * 0.55 + C.r * 0.25 + run * 0.35 + (COLOR.a - 0.5) * 0.9 + 0.12 * smoothstep(0.02, 0.0, ed) + 0.10 * smoothstep(0.3, 0.0, wp.y); float rust = soft ? 0.0 : smoothstep(0.66, 0.72, m); float halo = soft ? 0.0 : smoothstep(0.52, 0.68, m);
	vec3 paint = COLOR.rgb * (0.7 + 0.5 * B.r) * (0.88 + 0.22 * C.g); paint = mix(paint, paint * vec3(0.62, 0.42, 0.30), halo * 0.7); paint *= 1.0 - 0.45 * smoothstep(0.52, 0.72, run);
	vec3 ru = mix(vec3(0.085, 0.034, 0.018), vec3(0.215, 0.085, 0.034), smoothstep(0.2, 0.8, C.r * 0.6 + C.g * 0.45)); ru = mix(ru, vec3(0.05, 0.03, 0.025), smoothstep(0.55, 0.3, C.a) * 0.4);
	ALBEDO = mix(paint, ru, rust); METALLIC = mix(bare ? 0.85 : 0.0, 0.12, rust); ROUGHNESS = soft ? 0.85 : mix((bare ? 0.38 : 0.42) + 0.22 * C.r, 0.86 - 0.2 * smoothstep(0.55, 0.7, run), rust); SPECULAR = 0.5;
	float k = soft ? 0.002 : 0.0005 + 0.0022 * rust; NORMAL = bump(NORMAL, TANGENT, BINORMAL, C.r * k + C.g * k * 0.5, Cu.r * k + Cu.g * k * 0.5, Cv.r * k + Cv.g * k * 0.5, e, 1.0);
	if (!soft) { NORMAL = press(NORMAL, VERTEX, -0.0012 * rust + (hs.x > 0.0 || bare ? 0.0 : 0.010 * smoothstep(0.35, 0.65, texture(tex, u * 0.31 + 0.13).r)), 0.7); }   // paint stands proud of the rust; thin sheet is dented
}
