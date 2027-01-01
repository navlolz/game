shader_type spatial;
// The workbench: oiled planks of real timber, used for years. Grain with growth rings and pores, knots, a gap between the
// planks, edges rubbed pale, knife scratches, rings from wet jars and a few drips of paint. Vertex colour = kind of wood.
uniform float worn = 1.0;
varying vec3 lp;
varying vec3 ln;
varying vec3 vcol;
void vertex() {
	lp = VERTEX;
	ln = NORMAL;
	vcol = mix(COLOR.rgb / 12.92, pow((max(COLOR.rgb, vec3(0.0)) + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), COLOR.rgb));
}
float h(vec2 p) { return fract(sin(round(dot(p, vec2(127.1, 311.7)) * 10.0) * 0.1) * 43758.5453); }
float n(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y);
}
float fb(vec2 p) { return n(p) * 0.55 + n(p * 2.1 + 3.7) * 0.3 + n(p * 4.3 + 1.9) * 0.15; }
void fragment() {
	bool top = abs(ln.y) > 0.6;
	bool end = abs(ln.x) > 0.6;
	float far = smoothstep(0.9, 3.0, length(VERTEX));
	vec2 p = top ? lp.xz : (end ? vec2(lp.z, lp.y) : lp.xy);
	float plank = top || end ? floor((lp.z + 0.345) / 0.138) : 9.0 + floor(lp.y * 7.0);
	vec2 q = vec2(p.x * 1.0 + h(vec2(plank, 2.0)) * 7.0, p.y + h(vec2(plank, 5.0)) * 3.0);
	float g;
	float pore;
	if (end) {                       // sawn ends show the rings themselves
		vec2 c = vec2(fract((lp.z + 0.345) / 0.138) - 0.5 + (h(vec2(plank, 1.0)) - 0.5), (lp.y - 0.8) * 7.0);
		g = 0.5 + 0.5 * sin(length(c) * 70.0 + 3.0 * n(c * 9.0));
		pore = n(p * 900.0);
	} else {
		// a knot pushes the grain aside
		vec2 k = vec2(q.x * 1.4, q.y * 7.0);
		vec2 kc = floor(k) + 0.5 + (vec2(h(floor(k)), h(floor(k) + 7.0)) - 0.5) * 0.4;
		float kn = step(0.86, h(floor(k) + 3.0)) * exp(-dot((k - kc) * vec2(5.0, 1.8), (k - kc) * vec2(5.0, 1.8)) * 4.0);
		float bend = fb(vec2(q.x * 2.2, q.y * 11.0)) * 0.05 + kn * 0.03;
		float ring = (q.y + bend) * 150.0 + fb(vec2(q.x * 5.0, q.y * 40.0)) * 2.4;
		g = 0.5 + 0.5 * sin(ring);
		g = mix(pow(max(g, 0.0), 1.6), fb(vec2(q.x * 7.0, q.y * 330.0)), 0.5);
		g = mix(g, 0.0, kn * 0.9);
		pore = smoothstep(0.66, 0.86, n(vec2(q.x * 42.0, q.y * 1500.0)));
	}
	g = mix(g, 0.5, far * 0.6);
	vec3 col = vcol * vec3(1.0, 1.03, 0.74) * (0.86 + 0.26 * h(vec2(plank, 9.0)));
	col = mix(col * vec3(0.60, 0.56, 0.50), col * 1.18, g);
	col *= 1.0 - 0.32 * pore * (1.0 - far);
	float ro = 0.52 + 0.18 * (1.0 - g);
	if (top) {
		float seam = abs(fract((lp.z + 0.345) / 0.138 + 0.5) - 0.5) * 0.138;
		col *= mix(0.28, 1.0, smoothstep(0.0006, 0.0022, seam + 0.0004 * n(vec2(lp.x * 90.0, plank))));
		// handled for years: darker in the middle where it is oily, pale where the edge is rubbed
		float edge = smoothstep(0.03, 0.0, 0.345 - abs(lp.z)) + smoothstep(0.03, 0.0, 0.95 - abs(lp.x));
		col = mix(col, col * 1.25 + 0.03, clamp(edge * (0.4 + 0.6 * n(lp.xz * 60.0)), 0.0, 1.0) * 0.5 * worn);
		float stain = smoothstep(0.55, 0.8, fb(lp.xz * vec2(4.0, 7.0) + 5.0));
		col *= 1.0 - 0.26 * stain * worn;
		ro -= 0.12 * stain;
		// rings left by wet jars and mugs
		for (int k = 0; k < 5; k++) {
			vec2 c = vec2(h(vec2(float(k), 11.0)) * 1.8 - 0.9, h(vec2(float(k), 13.0)) * 0.56 - 0.28);
			float d = length(lp.xz - c), r = 0.034 + 0.014 * h(vec2(float(k), 17.0));
			float a = atan(lp.z - c.y, lp.x - c.x);
			float ringed = exp(-pow(abs(d - r) / 0.0022, 2.0)) * smoothstep(0.2, 0.6, n(vec2(a * 1.4, float(k) * 5.0)));
			col *= 1.0 - 0.38 * ringed * worn;
		}
		// scratches
		float cut = 0.0;
		for (int k = 0; k < 10; k++) {
			float a = h(vec2(float(k), 3.0)) * 3.14;
			vec2 d = vec2(cos(a), sin(a));
			vec2 o = lp.xz - vec2(h(vec2(float(k), 8.0)) * 1.8 - 0.9, h(vec2(float(k), 5.0)) * 0.6 - 0.3);
			cut = max(cut, smoothstep(0.0009, 0.0003, abs(dot(o, vec2(-d.y, d.x)))) * smoothstep(0.1, 0.04, abs(dot(o, d))));
		}
		col = mix(col, col * 0.55, cut * (1.0 - far) * worn);
		// specks of paint
		vec2 s = lp.xz * 46.0;
		vec2 sc = fract(s) - 0.5 - (vec2(h(floor(s) + 1.0), h(floor(s) + 2.0)) - 0.5) * 0.6;
		float speck = step(0.972, h(floor(s))) * smoothstep(0.16, 0.12, length(sc)) * worn;
		col = mix(col, h(floor(s) + 4.0) > 0.5 ? vec3(0.10, 0.33, 0.36) : vec3(0.62, 0.60, 0.54), speck * 0.8);
	}
	ALBEDO = col;
	ROUGHNESS = ro;
	SPECULAR = 0.35;
}
