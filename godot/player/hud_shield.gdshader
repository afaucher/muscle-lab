shader_type canvas_item;
// A shield with an invented emblem: a spear point between ribs. COLOR.r = how whole (1 bright, 0 lost), COLOR.b = white flash.
varying vec3 say; varying float show;
void vertex() { say = COLOR.rgb; show = COLOR.a; }

float seg(vec2 p, vec2 a, vec2 b) { vec2 pa = p - a, ba = b - a; return length(pa - ba * clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0)); }

float shield(vec2 p) {                       // p.x mirrored; y down, about -1..1
	p.x = abs(p.x);
	float side = p.x - 0.78;
	float top = -p.y - 0.80 - 0.13 * smoothstep(0.0, 0.42, 0.42 - p.x) + 0.10 * smoothstep(0.42, 0.78, p.x) * 0.0;
	// lower part: one arc each side, meeting in a point
	float low = length(p - vec2(-0.62, -0.10)) - 1.40;
	float d = max(max(side, top), p.y > -0.10 ? low : side);
	// clipped shoulders
	d = max(d, dot(p - vec2(0.78, -0.62), normalize(vec2(0.75, -1.0))));
	return d;
}

float emblem(vec2 p) {
	p.x = abs(p.x);
	float d = max(dot(p - vec2(0.0, -0.58), normalize(vec2(1.0, -0.42))), dot(p - vec2(0.0, 0.62), normalize(vec2(1.0, 0.20))));   // spear point
	for (int i = 0; i < 3; i++) {
		float y = -0.30 + 0.27 * float(i);
		float l = 0.56 - 0.09 * float(i);
		d = min(d, seg(p, vec2(0.30, y + 0.10), vec2(l, y - 0.06)) - 0.062);
	}
	return d;
}

void fragment() {
	vec2 p = (UV - vec2(0.5, 0.47)) * vec2(2.12, 2.44);
	float px = fwidth(p.y) + 1e-5;
	float d = shield(p);
	float e = emblem(p * 1.12 - vec2(0.0, -0.02));
	vec2 g = vec2(shield(p + vec2(0.02, 0.0)) - shield(p - vec2(0.02, 0.0)), shield(p + vec2(0.0, 0.02)) - shield(p - vec2(0.0, 0.02))) / 0.04;
	vec2 ge = vec2(emblem((p + vec2(0.02, 0.0)) * 1.12) - emblem((p - vec2(0.02, 0.0)) * 1.12), emblem((p + vec2(0.0, 0.02)) * 1.12) - emblem((p - vec2(0.0, 0.02)) * 1.12)) / 0.04;
	float rim = smoothstep(-0.17, -0.10, d);
	float light = 0.62 - 0.22 * p.y - 0.10 * p.x;
	light += rim * (-0.42 * g.y - 0.22 * g.x) * (d > -0.075 ? 1.0 : -0.6);
	float mark = clamp(0.5 - e / px * 0.9, 0.0, 1.0);
	float bevel = smoothstep(0.075, 0.0, abs(e));
	light += bevel * (0.34 * ge.y + 0.16 * ge.x);
	light -= 0.16 * mark;
	light += 0.35 * exp(-pow((p.x + p.y * 0.55 + 0.25) * 4.0, 2.0)) * (1.0 - rim) * 0.6;
	vec3 gold = mix(vec3(0.16, 0.07, 0.01), vec3(0.93, 0.62, 0.18), smoothstep(0.0, 0.62, light));
	gold = mix(gold, vec3(1.0, 0.92, 0.62), smoothstep(0.62, 1.1, light));
	float body = clamp(0.5 - d / px, 0.0, 1.0);
	float back = clamp(0.5 - (d - 0.07) / px, 0.0, 1.0) * 0.75;
	vec4 live = vec4(mix(vec3(0.0), gold, body), max(body, back));
	float line = clamp(0.5 - (abs(d + 0.045) - 0.045) / px, 0.0, 1.0);
	vec4 lost = vec4(mix(vec3(0.0), vec3(0.40, 0.33, 0.24), max(line, mark * 0.35)), body * mix(0.45, 0.8, line));
	COLOR = mix(lost, live, say.r);
	COLOR.rgb += vec3(1.0, 0.9, 0.7) * say.b * body;
	COLOR.a = clamp(COLOR.a + say.b * body, 0.0, 1.0) * show;
}
