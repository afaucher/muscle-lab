shader_type canvas_item;
// One cartridge lying on its side, bullet to the left. COLOR.r = how full (1 live, 0 spent), COLOR.g = kind / 4, COLOR.b = white flash.
varying vec3 say; varying float show;
void vertex() { say = COLOR.rgb; show = COLOR.a; }

const float LONG[4] = float[](3.2, 3.2, 4.6, 2.75);

// half height of the outline at x, by kind
float outline(float x, int kind) {
	if (kind == 3) {
		if (x < 0.07 || x > 2.68) return -0.2;
		if (x > 2.55) return 0.46;
		if (x > 1.85) return 0.425;
		return 0.41 - 0.16 * pow(clamp((0.26 - x) / 0.19, 0.0, 1.0), 2.4);
	}
	if (kind == 2) {
		if (x < 0.07 || x > 4.53) return -0.2;
		if (x < 1.32) return 0.205 * pow(clamp(sin((x - 0.05) / 1.27 * 1.5708), 0.0, 1.0), 0.72);
		if (x < 1.72) return 0.235;
		if (x < 2.05) return mix(0.235, 0.385, (x - 1.72) / 0.33);
		if (x < 4.24) return 0.385 + 0.018 * (x - 2.05) / 2.2;
		if (x < 4.36) return 0.31;
		return 0.405;
	}
	if (x < 0.07 || x > 3.13) return -0.2;
	if (x < 1.12) { float k = (1.12 - x) / 1.05; return 0.37 * sqrt(max(0.0, 1.0 - pow(k, 2.3))); }
	if (x < 2.80) return 0.405;
	if (x < 2.92) return 0.325;
	return 0.415;
}

vec3 metal(vec3 dark, vec3 mid, vec3 light, float n) {
	// what a polished cylinder shows: sky band, hot line, dark waist, floor bounce
	float hot = exp(-pow((n + 0.42) * 5.0, 2.0));
	float sky = smoothstep(0.25, -0.75, n);
	float bounce = exp(-pow((n - 0.72) * 5.5, 2.0));
	vec3 c = mix(dark, mid, 0.25 + 0.75 * sky);
	c = mix(c, light, hot * 0.95);
	c += mid * bounce * 0.45;
	return c * (1.0 - 0.55 * smoothstep(0.72, 1.0, abs(n)));
}

void fragment() {
	int kind = int(say.g * 4.0 + 0.5);
	float x = UV.x * LONG[kind];
	float y = UV.y - 0.5;
	float h = outline(x, kind);
	float px = fwidth(y) + 1e-5;
	float slope = (outline(x + 0.02, kind) - outline(x - 0.02, kind)) / 0.04;
	if (abs(slope) > 1.2 && x > 1.5) slope = 0.0;                 // a step, not a slope
	slope = clamp(slope, -3.0, 3.0);
	float d = (abs(y) - h) / sqrt(1.0 + slope * slope);
	d = max(d, max(0.07 - x, x - (LONG[kind] - 0.07)));
	float n = clamp(y / max(h, 0.02), -1.0, 1.0);
	vec3 brass = metal(vec3(0.20, 0.10, 0.02), vec3(0.80, 0.52, 0.17), vec3(1.0, 0.93, 0.66), n);
	vec3 copper = metal(vec3(0.17, 0.06, 0.03), vec3(0.72, 0.36, 0.19), vec3(1.0, 0.80, 0.62), n);
	vec3 steel = metal(vec3(0.05, 0.05, 0.06), vec3(0.34, 0.35, 0.38), vec3(0.92, 0.94, 1.0), n);
	vec3 c = brass;
	float seam = 0.0;
	if (kind == 3) {
		vec3 hull = metal(vec3(0.16, 0.01, 0.01), vec3(0.62, 0.07, 0.05), vec3(1.0, 0.55, 0.45), n);
		float ribs = 0.5 + 0.5 * cos(asin(n) * 22.0);
		hull *= mix(1.0, 0.72 + 0.4 * ribs, smoothstep(0.35, 0.5, x) * smoothstep(0.09, 0.03, px));
		if (x < 1.85) c = hull;
		seam = smoothstep(0.045, 0.0, abs(x - 1.86)) + 0.7 * smoothstep(0.04, 0.0, abs(x - 2.55)) + 0.45 * smoothstep(0.03, 0.0, abs(x - 0.36));
	} else if (kind == 2) {
		if (x < 1.34) c = copper;
		seam = smoothstep(0.045, 0.0, abs(x - 1.33)) + 0.6 * smoothstep(0.07, 0.03, abs(x - 4.30));
	} else {
		if (x < 1.13) c = kind == 1 ? steel : copper;
		if (kind == 1 && x < 0.62) c = metal(vec3(0.30, 0.0, 0.0), vec3(1.0, 0.10, 0.04), vec3(1.0, 0.72, 0.55), n) * 1.1;
		if (kind == 1) c = mix(c, vec3(1.0, 0.16, 0.05) * (1.0 - 0.5 * n * n), smoothstep(0.05, 0.03, abs(x - 1.62)));
		seam = smoothstep(0.05, 0.0, abs(x - 1.13)) + 0.6 * smoothstep(0.07, 0.03, abs(x - 2.86));
	}
	c *= 1.0 - 0.6 * clamp(seam, 0.0, 1.0);
	float body = clamp(0.5 - d / px, 0.0, 1.0);
	// spent: a dark empty outline
	float w = max(0.035, px * 1.1);
	float line = clamp(0.5 - (abs(d + w) - w) / px, 0.0, 1.0);
	vec4 empty = vec4(mix(vec3(0.0), vec3(0.52, 0.46, 0.36), line), body * mix(0.42, 0.75, line));
	float back = clamp(0.5 - (d - 0.055) / px, 0.0, 1.0) * 0.75;       // dark edge so it reads on a bright wall
	vec4 live = vec4(mix(vec3(0.0), c, body), max(body, back));
	COLOR = mix(empty, live, say.r);
	COLOR.rgb += vec3(1.0, 0.85, 0.55) * say.b * body;
	COLOR.a = clamp(COLOR.a + say.b * body, 0.0, 1.0) * show;
}
