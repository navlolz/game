shader_type spatial;
// Filter foam: open pores, moulded ribs, and brown-green gunk that builds up as it catches things.
uniform float gunk = 0.0;
varying vec3 lp;
varying vec3 ln;
void vertex() {
	lp = VERTEX;
	ln = NORMAL;
	float rib = sin(VERTEX.y * 520.0);
	VERTEX.xz *= 1.0 + 0.012 * rib * step(abs(NORMAL.y), 0.5);
}
float h3(vec3 p) { return fract(sin(round(dot(p, vec3(127.1, 311.7, 74.7)) * 10.0) * 0.1) * 43758.5453); }
float n3(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h3(i), h3(i + vec3(1, 0, 0)), f.x), mix(h3(i + vec3(0, 1, 0)), h3(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(h3(i + vec3(0, 0, 1)), h3(i + vec3(1, 0, 1)), f.x), mix(h3(i + vec3(0, 1, 1)), h3(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}
void fragment() {
	float near = clamp(1.6 - length(fwidth(lp)) * 900.0, 0.0, 1.0);
	float pore = smoothstep(0.34, 0.6, n3(lp * 900.0)) * 0.6 + 0.4 * smoothstep(0.3, 0.65, n3(lp * 1900.0));
	pore = mix(0.62, pore, near);
	float rib = 0.5 + 0.5 * sin(lp.y * 520.0);
	vec3 col = vec3(0.055, 0.062, 0.075) * (0.35 + 1.0 * pore) * mix(0.6, 1.1, rib);
	float g = smoothstep(1.0 - gunk * 1.05, 1.25 - gunk * 0.9, n3(lp * 95.0) * 0.65 + n3(lp * 330.0) * 0.35 + 0.12 * (1.0 - rib));
	vec3 muck = mix(vec3(0.11, 0.075, 0.025), vec3(0.055, 0.075, 0.018), n3(lp * 60.0));
	col = mix(col, muck * (0.6 + 0.6 * pore), g * 0.92);
	ALBEDO = col;
	ROUGHNESS = 0.95;
	SPECULAR = 0.15;
}
