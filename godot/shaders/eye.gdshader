shader_type spatial;
varying vec3 o;
void vertex() { o = normalize(VERTEX); }
void fragment() { float a = acos(clamp(o.z, -1.0, 1.0)); float pup = smoothstep(0.17, 0.2, a), iris = 1.0 - smoothstep(0.42, 0.47, a); vec3 ir = mix(vec3(1.0, 0.55, 0.05), vec3(0.7, 0.12, 0.0), smoothstep(0.2, 0.45, a)); float v = smoothstep(0.02, 0.0, abs(sin(atan(o.y, o.x) * 7.0 + a * 5.0)) * a) * 0.4; ALBEDO = mix(mix(vec3(0.75, 0.66, 0.55), vec3(0.5, 0.05, 0.04), v), ir * 0.5, iris) * pup; EMISSION = ir * iris * pup * 1.6; ROUGHNESS = 0.08; }
