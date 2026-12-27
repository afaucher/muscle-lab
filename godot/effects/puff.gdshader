shader_type spatial;
// Dust, smoke, blood mist and fire: soft lumps that turn to face you. COLOR comes from the particle; glow makes it fire that cools to smoke.
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled, diffuse_lambert_wrap, specular_disabled;
uniform float glow = 0.0; varying float age; varying float sd;
float h(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float n(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y); }
void vertex() {
	age = INSTANCE_CUSTOM.y; sd = INSTANCE_CUSTOM.x + float(INSTANCE_ID) * 0.37; mat4 w = mat4(normalize(INV_VIEW_MATRIX[0]), normalize(INV_VIEW_MATRIX[1]), normalize(INV_VIEW_MATRIX[2]), MODEL_MATRIX[3]);
	float a = sd * 6.28 + age * (fract(sd * 7.0) - 0.5) * 1.5; mat4 t = mat4(vec4(cos(a), -sin(a), 0, 0), vec4(sin(a), cos(a), 0, 0), vec4(0, 0, 1, 0), vec4(0, 0, 0, 1)); float s = length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * w * t * mat4(vec4(s, 0, 0, 0), vec4(0, s, 0, 0), vec4(0, 0, s, 0), vec4(0, 0, 0, 1)); NORMAL = vec3(0, 0, 1);
}
void fragment() {
	vec2 p = UV * 2.0 - 1.0; float r = length(p); float q = n(p * 2.2 + sd * 40.0) * 0.6 + n(p * 5.0 + sd * 17.0) * 0.4; float al = smoothstep(1.0, 0.15, r + (q - 0.4) * 0.9);
	float hot = glow * pow(1.0 - age, 3.0); ALBEDO = COLOR.rgb * (0.7 + 0.5 * q); EMISSION = mix(vec3(1.0, 0.25, 0.04), vec3(1.0, 0.85, 0.5), clamp(hot * q * 1.6, 0.0, 1.0)) * hot * 6.0 * al; ALPHA = al * COLOR.a * (1.0 - age * age);
}
