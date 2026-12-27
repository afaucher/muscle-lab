shader_type canvas_item;
// Red from the edge of the screen where the blow came from.
uniform float side = 0.0;     // -1 left .. 1 right, 0 all round
uniform float show = 0.0;
uniform vec2 size = vec2(1600.0, 900.0);

float hash(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5453); }
float noise(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + 1.0), f.x), f.y); }

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	vec2 q = UV * size / size.y;
	float n = noise(q * 7.0) * 0.6 + noise(q * 17.0) * 0.3 + noise(q * 41.0) * 0.1;
	float all_round = pow(length(p * vec2(0.80, 0.78)), 3.2);
	float one = pow(clamp(p.x * sign(side + 1e-4) * 0.5 + 0.5, 0.0, 1.0), 3.0) * (0.75 + 0.5 * p.y * p.y);
	float k = mix(all_round, one * 1.15 + all_round * 0.35, clamp(abs(side), 0.0, 1.0));
	k = smoothstep(0.30, 1.05, k + (n - 0.5) * 0.35);
	vec3 col = mix(vec3(0.85, 0.05, 0.02), vec3(0.30, 0.0, 0.0), smoothstep(0.45, 1.0, k));
	COLOR = vec4(col, k * show * 0.85);
}
