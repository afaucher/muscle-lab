shader_type spatial;
// Rough sawn boards; the grain runs along UV.x.
#include "dock.gdshaderinc"
void vertex() { CARRY }
float grain(vec2 u) { float w = texture(tex, u * vec2(0.35, 1.3)).r; return texture(tex, vec2(u.x * 0.22, u.y * 4.2 + w * 0.25)).r * 0.6 + texture(tex, vec2(u.x * 0.6, u.y * 11.0)).g * 0.4; }
void fragment() {
	vec2 u = UV + vec2(seed * 9.7, seed * 6.1); float g = grain(u), gu = grain(u + vec2(0.003, 0.0)), gv = grain(u + vec2(0.0, 0.003)); vec4 B = texture(tex, u * 0.6), C = texture(tex, u * 2.2); float ed = edge_dist();
	vec3 col = mix(vec3(0.080, 0.056, 0.036), vec3(0.235, 0.175, 0.115), smoothstep(0.25, 0.75, g)) * (0.75 + 0.5 * fract(seed * 13.7)); float grey = smoothstep(0.35, 0.7, B.r + 0.25 * fract(seed * 5.3)); col = mix(col, vec3(dot(col, vec3(0.4))) * vec3(1.02, 0.98, 0.9), grey * 0.6);
	col *= 1.0 - 0.6 * smoothstep(0.52, 0.72, B.r * 0.6 + C.r * 0.4); col *= mix(0.45, 1.0, smoothstep(0.0, 0.016, ed + (C.g - 0.5) * 0.008)); col *= mix(0.5, 1.0, smoothstep(0.0, 0.45, wp.y));
	vec2 q = vec2(max(hs.x, max(hs.y, hs.z)) - 0.045 - abs(UV.x), abs(abs(UV.y) - 0.026)); float nail = 1.0 - smoothstep(0.0035, 0.005, length(q)); col = mix(col, vec3(0.05, 0.03, 0.022), nail);
	NORMAL = bump(NORMAL, TANGENT, BINORMAL, g, gu, gv, 0.003, 0.0030); NORMAL = press(NORMAL, VERTEX, -0.002 * nail - 0.004 * (1.0 - smoothstep(0.0, 0.016, ed + (C.g - 0.5) * 0.008)) + 0.0009 * texture(tex, vec2(u.x * 9.0, u.y * 0.25)).r - 0.003 * smoothstep(0.60, 0.75, B.r * 0.6 + C.r * 0.4), 0.9); ALBEDO = col; ROUGHNESS = 0.82 - 0.25 * smoothstep(0.4, 0.0, wp.y); SPECULAR = 0.3;
}
