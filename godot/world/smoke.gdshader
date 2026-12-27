shader_type spatial;
render_mode unshaded, depth_draw_never, cull_disabled, shadows_disabled;
// Drifting steam on a quad that turns to the camera. COLOR = tint and thickness; INSTANCE_CUSTOM: x = seed, y = 1 for a rising plume
uniform sampler2D tex : repeat_enable, filter_linear_mipmap;
uniform sampler2D depth : hint_depth_texture, filter_nearest;
varying float sd; varying float plume;
void vertex() {
	sd = INSTANCE_CUSTOM.x; plume = INSTANCE_CUSTOM.y; vec3 o = MODEL_MATRIX[3].xyz; vec3 f = normalize(CAMERA_POSITION_WORLD - o); f.y *= 0.15; f = normalize(f); vec3 r = normalize(cross(vec3(0, 1, 0), f)); vec3 s = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), 1.0);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(o + r * VERTEX.x * s.x + cross(f, r) * VERTEX.y * s.y, 1.0);
	VERTEX = (inverse(MODEL_MATRIX) * vec4(o + r * VERTEX.x * s.x + cross(f, r) * VERTEX.y * s.y, 1.0)).xyz;
}
void fragment() {
	vec2 p = UV - 0.5; float t = TIME * 0.05; vec2 q = UV * vec2(0.42, 0.42) + vec2(sd * 5.0, sd * 3.0); float up = plume > 0.5 ? 0.09 : 0.012; vec2 w = vec2(texture(tex, q * 0.7 + vec2(t * 0.3, TIME * up * 0.6)).r, texture(tex, q * 0.7 + 0.4 + vec2(-t * 0.2, TIME * up * 0.5)).r) - 0.5;
	float n = texture(tex, q + w * 0.22 + vec2(t * 0.15, TIME * up)).r; float n2 = texture(tex, q * 2.3 + w * 0.3 + vec2(-t * 0.2, TIME * up * 1.8)).r; float d = smoothstep(0.34, 0.78, n * 0.7 + n2 * 0.3 + 0.04);
	float mask; if (plume > 0.5) { float y = 1.0 - UV.y; float wd = mix(0.05, 0.42, sqrt(y)); mask = exp(-pow((p.x + w.x * 0.35 * y) / wd, 2.0) * 2.5) * smoothstep(0.0, 0.06, y) * smoothstep(1.0, 0.35, y); d = mix(1.0, d, smoothstep(0.0, 0.35, y)); } else mask = smoothstep(0.5, 0.08, length(p + w * 0.25));
	float z = texture(depth, SCREEN_UV).r; vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, z, 1.0); float gap = VERTEX.z - v.z / v.w; float soft = clamp(gap / 0.7, 0.0, 1.0) * smoothstep(0.5, 2.2, -VERTEX.z);
	ALBEDO = COLOR.rgb * (0.65 + 0.7 * n2); ALPHA = clamp(d * mask * COLOR.a * soft, 0.0, 1.0);
}
