shader_type spatial;
// Cork board: pressed granules in different browns, dark gaps between them, old pin holes.
varying vec3 lp;
void vertex() { lp = VERTEX; }
vec2 h2(vec2 p) { return fract(sin(vec2(round(dot(p, vec2(127.1, 311.7)) * 10.0) * 0.1, round(dot(p, vec2(269.5, 183.3)) * 10.0) * 0.1)) * 43758.5453); }
void fragment() {
	vec2 p = lp.xy * 260.0;
	vec2 ip = floor(p), fp = fract(p);
	float f1 = 8.0, f2 = 8.0;
	vec2 id = vec2(0.0);
	for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) {
		vec2 g = vec2(float(x), float(y));
		float d = length(g + h2(ip + g) - fp);
		if (d < f1) { f2 = f1; f1 = d; id = ip + g; } else if (d < f2) { f2 = d; }
	}
	float near = clamp(1.4 - length(fwidth(p)) * 0.9, 0.0, 1.0);
	vec2 r = h2(id + 3.0);
	vec3 c = mix(vec3(0.50, 0.33, 0.18), vec3(0.62, 0.43, 0.25), r.x);
	c = mix(c, vec3(0.27, 0.16, 0.085), step(0.92, r.y));
	c *= mix(0.78, 1.0, smoothstep(0.0, 0.16, f2 - f1));
	float pin = smoothstep(0.09, 0.05, length(fract(p / 17.0) - 0.2 - 0.6 * h2(floor(p / 17.0)))) * step(0.7, h2(floor(p / 17.0) + 7.0).x);
	c *= 1.0 - 0.7 * pin;
	ALBEDO = mix(vec3(0.52, 0.355, 0.20), c, near);
	ROUGHNESS = 0.95;
	SPECULAR = 0.1;
}
