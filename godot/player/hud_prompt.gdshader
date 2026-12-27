shader_type canvas_item;
// The glowing frame behind RELOAD. The quad is `size` px and leaves `pad` px all round for the glow.
uniform vec2 size = vec2(300.0, 120.0);
uniform float pad = 40.0;
uniform float heat = 1.0;    // 0 calm .. 1 hot
uniform float show = 1.0;

float box(vec2 p, vec2 b, float cut) {        // a box with its corners cut off
	p = abs(p) - b;
	float d = max(p.x, p.y);
	return max(d, (p.x + p.y + cut) * 0.7071);
}

void fragment() {
	vec2 p = (UV - 0.5) * size;
	vec2 b = size * 0.5 - pad;
	float u = b.y / 30.0;
	float px = fwidth(p.y);
	float d = box(p, b, 9.0 * u);
	float inside = clamp(0.5 - d / px, 0.0, 1.0);
	float line = clamp(0.5 - (abs(d + 1.6 * u) - 1.3 * u) / px, 0.0, 1.0);
	float in_line = clamp(0.5 - (abs(d + 6.0 * u) - 0.45 * u) / px, 0.0, 1.0);
	// side marks, like clamps on the frame
	float mark = clamp(0.5 - (max(abs(abs(p.x) - b.x - 6.0 * u) - 1.4 * u, abs(p.y) - 13.0 * u)) / px, 0.0, 1.0);
	float glow = exp(-max(d, 0.0) / (8.0 * u)) * 0.55 + exp(-max(d, 0.0) / (pad * 0.35)) * 0.3;
	glow *= smoothstep(0.0, pad * 0.6, min(size.x * 0.5 - abs(p.x), size.y * 0.5 - abs(p.y)));
	float inner = exp(-max(-d, 0.0) / (10.0 * u));
	vec3 red = mix(vec3(0.85, 0.14, 0.05), vec3(1.0, 0.20, 0.07), heat);
	vec3 fill = mix(vec3(0.05, 0.008, 0.005), red * 0.42, inner * (0.35 + 0.65 * heat));
	fill *= 0.93 + 0.07 * sin(p.y / u * 2.1);
	vec3 col = mix(red, fill, inside);
	float a = mix(glow * (0.35 + 0.65 * heat), 0.82, inside);
	float hard = max(line, mark);
	col = mix(col, mix(vec3(1.0, 0.33, 0.14), vec3(1.0, 0.62, 0.36), heat), hard);
	a = max(a, hard);
	col = mix(col, red * 1.1, in_line * 0.8);
	COLOR = vec4(col, a * show);
}
