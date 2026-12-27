shader_type spatial;
// Old water pipe seen from close by: brown scale, bright scratches where it has hit things, dried blood towards the elbow.
render_mode cull_disabled;
uniform sampler2D tex : repeat_enable, filter_linear_mipmap_anisotropic;
varying vec3 lp; varying float sd;
void vertex() { lp = VERTEX; sd = CUSTOM0.w; }
float relief(vec2 u) { vec4 a = texture(tex, u * 5.0), b = texture(tex, u * 14.0); return a.r * 0.6 + b.r * 0.25 + b.g * 0.15; }
void fragment() {
	vec2 u = UV + sd * vec2(3.1, 1.7); float along = dot(lp, normalize(vec3(0.85, 0.0, 0.5))); vec4 A = texture(tex, u * 3.0), B = texture(tex, u * 11.0); float h = relief(u), hu = relief(u + vec2(0.0008, 0.0)), hv = relief(u + vec2(0.0, 0.0008));
	float rust = smoothstep(0.46, 0.60, A.r * 0.6 + B.r * 0.3 + COLOR.a * 0.25 - 0.05); vec3 iron = vec3(0.20, 0.19, 0.18) * (0.7 + 0.5 * B.r); vec3 ru = mix(vec3(0.040, 0.020, 0.013), vec3(0.150, 0.066, 0.030), smoothstep(0.3, 0.75, B.r * 0.6 + B.g * 0.4)); ru = mix(ru, vec3(0.20, 0.115, 0.06), smoothstep(0.62, 0.75, A.r) * 0.5);
	float hand = smoothstep(0.10, 0.03, abs(along - 0.01)); rust *= 1.0 - 0.45 * hand; vec3 col = mix(iron, ru, rust); float metal = mix(0.9, 0.1, rust); float rough = mix(0.36 + 0.2 * B.r, 0.86, rust);
	float sc = smoothstep(0.735, 0.76, texture(tex, vec2(u.x * 26.0 + u.y * 5.0, u.y * 3.0)).r) * smoothstep(0.2, 0.4, along); col = mix(col, vec3(0.42, 0.40, 0.38), sc * 0.7); metal = mix(metal, 0.95, sc * 0.7); rough = mix(rough, 0.32, sc * 0.7);
	float bl = smoothstep(0.50, 0.56, A.r * 0.55 + texture(tex, u * 1.3 + 0.4).r * 0.45 + 0.13 * smoothstep(0.30, 0.52, along) - 0.05) * smoothstep(0.24, 0.40, along); col = mix(col, vec3(0.040, 0.003, 0.003), bl * 0.9); rough = mix(rough, 0.28, bl * 0.8); metal *= 1.0 - bl;
	NORMAL = normalize(NORMAL - (TANGENT * (hu - h) + BINORMAL * (hv - h)) * mix(0.0006, 0.0022, rust) * (1.0 - 0.6 * bl) / 0.0008); ALBEDO = col * (COLOR.r < 0.02 ? 0.1 : 1.0); METALLIC = metal; ROUGHNESS = rough; SPECULAR = 0.5;
}
