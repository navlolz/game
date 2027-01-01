shader_type spatial;
// Tempered hardboard: brown pressed fibre, a hole every inch, darker inside and lit on its lower rim.
varying vec3 lp;
varying vec3 ln;
void vertex() { lp = VERTEX; ln = NORMAL; }
float h(vec2 p) { return fract(sin(round(dot(p, vec2(41.3, 289.1)) * 10.0) * 0.1) * 43758.5); }
float n(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y);
}
void fragment() {
	vec2 p = lp.xy;
	float far = smoothstep(0.8, 2.5, length(VERTEX));
	float fibre = n(p * vec2(900.0, 500.0)) * 0.5 + n(p * vec2(300.0, 260.0)) * 0.5;
	vec3 c = vec3(0.285, 0.205, 0.128) * (0.86 + 0.28 * mix(fibre, 0.5, far)) * (0.9 + 0.2 * n(p * 6.0));
	vec2 g = (fract(p / 0.0254) - 0.5) * 0.0254;
	float px = max(fwidth(p.x), fwidth(p.y));
	float d = length(g);
	float hole = smoothstep(0.0033 + px * 0.6, 0.0033 - px * 0.6, d) * step(0.6, ln.z);
	float rim = smoothstep(0.0046, 0.0036, d) * (1.0 - hole) * step(g.y, 0.0) * step(0.6, ln.z);
	c = mix(c * (1.0 + 0.45 * rim * (1.0 - far)), vec3(0.02, 0.013, 0.008), hole * 0.92);
	ALBEDO = c;
	ROUGHNESS = 0.55 + 0.2 * fibre;
	SPECULAR = 0.35;
}
