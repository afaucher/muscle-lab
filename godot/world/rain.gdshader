shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
// Water coming through the roof: thin falling streaks. INSTANCE_CUSTOM.x = when, .y = how fast
uniform float roof = 4.1;
varying float a;
void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz; float sp = 5.0 + 3.0 * INSTANCE_CUSTOM.y; float y = roof - mod(INSTANCE_CUSTOM.x * 40.0 + TIME * sp, roof + 1.5); vec3 f = CAMERA_POSITION_WORLD - o; f.y = 0.0; float d = length(f); vec3 r = normalize(cross(vec3(0, 1, 0), f / d));
	float w = max(0.0016, d * 0.0007); vec3 p = vec3(o.x, y, o.z) + r * VERTEX.x * w + vec3(0.03, 1.0, 0.0) * VERTEX.y * (0.16 + 0.16 * INSTANCE_CUSTOM.y); a = step(0.0, y) * 0.0016 / w * smoothstep(1.0, 2.5, d); POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(p, 1.0); }
void fragment() { ALBEDO = vec3(0.55, 0.65, 0.75); ALPHA = a * 0.30 * (1.0 - abs(UV.y - 0.5) * 2.0); }
