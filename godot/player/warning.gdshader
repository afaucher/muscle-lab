shader_type canvas_item;
// The pre-warning ring. The quad is square; r = 1 is the enemy's own circle.
uniform float reach = 2.2;      // half the quad, in radii
uniform float urgency = 0.0;    // 0 far off .. 1 the blow lands
uniform float show = 1.0;
uniform float turn = 0.0;       // radians, runs on by itself
uniform float beat = 0.0;       // 0..1 pulse near the end
uniform float faint = 0.0;      // 1 when a more urgent ring is up: thinner, quieter
uniform float bold = 1.0;       // widens lines when the ring is small on screen
uniform float gone = 0.0;       // 0..1 while it is let go
varying flat float px;

float arc(float r, float at, float half_w, float p) { return clamp(0.5 - (abs(r - at) - half_w) / p, 0.0, 1.0); }
// n marks round the circle, each `wide` of its share
float marks(float a, float n, float wide, float r, float p) { float k = a / 6.2831853 * n; float f = abs(fract(k) - 0.5) - wide * 0.5; return clamp(0.5 - f / n * 6.2831853 * r / p, 0.0, 1.0); }
float span(float r, float a, float b, float p) { return clamp((r - a) / p + 0.5, 0.0, 1.0) * clamp((b - r) / p + 0.5, 0.0, 1.0); }

void fragment() {
	vec2 q = (UV * 2.0 - 1.0) * reach;
	float p = fwidth(q.x);
	float r = length(q), a = atan(q.y, q.x) + 6.2831853;
	float near_end = smoothstep(0.72, 1.0, urgency);
	vec3 gold = vec3(1.0, 0.72, 0.22), red = vec3(1.0, 0.13, 0.06);
	vec3 hue = mix(gold, vec3(1.0, 0.56, 0.12), smoothstep(0.25, 0.60, urgency));
	hue = mix(hue, red, smoothstep(0.60, 0.88, urgency));
	float w = bold * mix(1.0, 0.8, faint);
	float home = 1.0 + 0.06 * beat * near_end + 0.35 * gone;

	// the home ring: stays put on the enemy
	float solid = arc(r, home, 0.024 * w, p);
	// ticks inside it, turning
	float fine = marks(a + turn, 60.0, 0.28, r, p) * span(r, home - 0.115 * w, home - 0.05 * w, p) * 0.9;
	float big = marks(a + turn, 12.0, 0.14, r, p) * span(r, home - 0.17 * w, home - 0.045 * w, p);
	// the closing ring: three broad arcs, turning the other way, arriving at the home ring as the blow lands
	float at = mix(1.95, 1.085, pow(clamp(urgency, 0.0, 1.0), 0.85)) + 0.06 * beat * near_end + 0.5 * gone;
	float gapped = marks(a - turn * 1.6 + 0.4, 3.0, mix(0.62, 0.90, urgency), r, p);
	float closing = arc(r, at, mix(0.030, 0.050, urgency) * w, p) * gapped;
	float shadow_ring = arc(r, at + 0.085 * w, 0.008 * w, p) * gapped * 0.7;
	// four wedges at the quarters, pointing in, riding on the closing ring
	vec2 c = abs(q); if (c.y > c.x) c = c.yx;
	float tip = at - 0.02 * w, wedge = max(tip - c.x, max(c.x - tip - 0.19 * w, c.y - (c.x - tip) * 0.42 - 0.012));
	float wedges = clamp(0.5 - wedge / p, 0.0, 1.0);
	// red brackets on the diagonals, once it is serious
	vec2 e = vec2(abs(q.x) + abs(q.y), abs(abs(q.x) - abs(q.y))) * 0.70711;
	float br = max(abs(e.x - home * 0.80) - 0.020 * w, e.y - 0.16);
	float bracket = clamp(0.5 - br / p, 0.0, 1.0) * smoothstep(0.35, 0.6, urgency);
	float heart = exp(-abs(r - home) * mix(16.0, 7.0, near_end)) * mix(0.18, 0.42, near_end) * (0.7 + 0.6 * beat);
	heart *= smoothstep(reach, reach * 0.8, r);

	float ink = max(max(max(solid, fine), max(big, closing)), max(max(shadow_ring, wedges), bracket));
	// dark lining so gold reads on a bright wall
	float lining = max(arc(r, home - 0.04 * w, 0.085 * w, p * 6.0), arc(r, at + 0.02, 0.09 * w, p * 6.0) * gapped) * 0.38;
	vec3 col = hue;
	col = mix(col, mix(vec3(1.0, 0.90, 0.60), vec3(1.0, 0.55, 0.40), smoothstep(0.5, 0.9, urgency)), 0.55 * closing + 0.6 * beat * near_end * ink);
	col = mix(col, red, bracket * 0.9 * (1.0 - closing));
	float flash = near_end * beat * 0.16 * smoothstep(1.0, 0.75, r / home);
	float arrive = smoothstep(0.0, 0.10, urgency + 0.03);
	float alpha = max(ink, max(heart + flash, lining * (1.0 - ink)));
	vec3 out_col = mix(vec3(0.0), col, clamp((ink + heart + flash) / max(alpha, 0.001), 0.0, 1.0));
	COLOR = vec4(out_col, clamp(alpha, 0.0, 1.0) * show * arrive * mix(1.0, 0.72, faint) * (1.0 - gone));
}
