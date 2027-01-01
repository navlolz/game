shader_type spatial;
// The scrubbing pad: a porous yellow sponge that takes on the green of what it wipes off.
uniform float grime = 0.0;
varying vec3 lp;
void vertex() { lp = VERTEX; }
float h3(vec3 p) { return fract(sin(round(dot(p, vec3(127.1, 311.7, 74.7)) * 10.0) * 0.1) * 43758.5453); }
float pores(vec3 p) {
	vec3 i = floor(p);
	float d = 1.0;
	for (int x = -1; x <= 1; x++) for (int y = -1; y <= 1; y++) {
		vec3 c = i + vec3(float(x), float(y), 0.0);
		vec2 o = vec2(h3(c), h3(c + 9.0));
		d = min(d, length(p.xy - c.xy - o) / (0.2 + 0.5 * h3(c + 4.0)));
	}
	return smoothstep(0.35, 0.75, d);
}
void fragment() {
	float k = min(pores(vec3(lp.xy / 0.0045, 1.0)), 0.35 + 0.65 * pores(vec3(lp.xy / 0.0018, 5.0)));
	vec3 col = mix(vec3(0.98, 0.83, 0.34), vec3(0.30, 0.42, 0.14), grime * (0.45 + 0.55 * h3(floor(lp / 0.0025))));
	ALBEDO = col * mix(0.5, 0.78, k);
	ROUGHNESS = 0.95;
	SPECULAR = 0.15;
}
