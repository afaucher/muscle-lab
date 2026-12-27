shader_type spatial;
// Everything the player holds or wears. Vertex colour: r how open (occlusion), g worn edge, b hollow, a tint.
uniform vec3 base : source_color = vec3(0.03);
uniform vec3 worn : source_color = vec3(0.3);      // colour of a rubbed edge
uniform float wear = 0.0;
uniform float metal = 0.0;
uniform float rough = 0.5;
uniform float shine = 0.5;
uniform sampler2D grain : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float grain_size = 0.02;                   // metres one tile covers
uniform float grain_deep = 1.0;
uniform float grain_tint = 0.0;                    // how much the hollows of the grain darken
uniform vec3 blood : source_color = vec3(0.0);     // colour under skin; 0 for none
uniform vec3 glow : source_color = vec3(0.0);
uniform float glow_power = 0.0;
uniform float stripe = 0.0;                        // red bars for the gun with exploding rounds
varying vec3 pos; varying vec3 nrm;

void vertex() {
	pos = VERTEX; nrm = NORMAL;
	Z_CLIP_SCALE = 0.5;            // drawn as if nearer, so an enemy at arm's length does not cut into it
}

void fragment() {
	vec3 n = normalize(nrm);
	vec3 w = pow(abs(n), vec3(5.0)); w /= w.x + w.y + w.z;
	vec3 p = pos / grain_size;
	vec4 gx = texture(grain, p.zy), gy = texture(grain, p.xz + 0.37), gz = texture(grain, p.xy + 0.71);
	vec3 bend = w.x * vec3(0.0, gx.g - 0.5, gx.r - 0.5) + w.y * vec3(gy.r - 0.5, 0.0, gy.g - 0.5) + w.z * vec3(gz.r - 0.5, gz.g - 0.5, 0.0);
	float high = dot(w, vec3(gx.b, gy.b, gz.b)), dull = dot(w, vec3(gx.a, gy.a, gz.a));
	vec3 m = normalize(n + bend * 2.0 * grain_deep);
	NORMAL = normalize(NORMAL + mat3(VIEW_MATRIX) * mat3(MODEL_MATRIX) * (m - n));
	float open = COLOR.r;
	float rub = clamp(smoothstep(0.42, 0.95, COLOR.g + (dull - 0.5) * 0.7) * wear, 0.0, 1.0);
	vec3 c = mix(base, worn, rub);
	c *= 1.0 - grain_tint * (1.0 - high);
	c *= 1.0 - 0.45 * COLOR.b;
	if (blood.r > 0.0) {                                   // skin: redder where thin, creased or pressed
		c = mix(c, c * blood * 1.6, clamp(0.55 * COLOR.b + 0.55 * (1.0 - COLOR.a) + 0.35 * (dull - 0.5), 0.0, 1.0));
	}
	if (stripe > 0.0) {
		float s = pos.z + 0.55 * (pos.y - 0.027);
		float bar = smoothstep(0.0003, 0.0, abs(abs(s + 0.112) - 0.0048) - 0.0028) * step(0.0125, abs(pos.x)) * step(0.017, pos.y);
		c = mix(c, vec3(0.55, 0.012, 0.008) * (0.8 + 0.4 * high), bar * stripe * (1.0 - rub));
	}
	ALBEDO = c;
	METALLIC = metal * mix(0.75, 1.0, rub);
	ROUGHNESS = clamp(rough + (dull - 0.5) * 0.8 - rub * 0.12, 0.06, 1.0);
	// steps finer than a pixel are rough, not sparkling
	vec3 fx = dFdx(n), fy = dFdy(n);
	ROUGHNESS = sqrt(min(1.0, ROUGHNESS * ROUGHNESS + min(0.30, 0.6 * (dot(fx, fx) + dot(fy, fy)))));
	SPECULAR = shine * mix(0.35, 1.0, open);
	AO = open * open * 0.6 + open * 0.4; AO_LIGHT_AFFECT = 0.65;
	if (blood.r > 0.0) { SSS_STRENGTH = 0.0; BACKLIGHT = blood * 0.10; }
	EMISSION = glow * glow_power;
}
