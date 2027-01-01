shader_type spatial;
// The green cutting mat on the workbench: a printed grid, a grainy skin, old knife cuts and stains.
varying vec3 lp;
varying vec3 ln;
void vertex() { lp = VERTEX; ln = NORMAL; }
float h(vec2 p) { return fract(sin(round(dot(p, vec2(41.3, 289.1)) * 10.0) * 0.1) * 43758.5); }
float n(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y);
}
float line(vec2 p, float step_, float w) {
	vec2 d = abs(fract(p / step_ + 0.5) - 0.5) * step_;
	vec2 a = max(fwidth(p), vec2(0.0002));
	vec2 l = clamp((w - d) / a + 0.5, 0.0, 1.0) * clamp(w * 2.0 / a, 0.0, 1.0);
	return max(l.x, l.y);
}
void fragment() {
	vec2 p = lp.xz;
	float far = smoothstep(0.5, 1.5, length(VERTEX));
	float grain = mix(n(p * 1700.0), 0.5, far);
	vec3 c = vec3(0.028, 0.142, 0.098) * (0.82 + 0.3 * n(p * 9.0)) * (0.9 + 0.2 * grain);
	float in_ = step(abs(p.x - 0.12), 0.531) * step(abs(p.y), 0.281);
	float l = (max(line(p - vec2(0.12, 0.0), 0.05, 0.0005), line(p - vec2(0.12, 0.0), 0.01, 0.00018) * 0.5) * in_);
	vec2 e = abs(abs(p - vec2(0.12, 0.0)) - vec2(0.531, 0.281));
	l = max(l, step(min(e.x, e.y), 0.0008) * step(abs(p.x - 0.12), 0.532) * step(abs(p.y), 0.282));
	l *= 0.55 + 0.45 * n(p * 60.0);           // worn print
	c = mix(c, vec3(0.50, 0.56, 0.32), l * 0.62);
	// cuts: thin straight scores at odd angles
	float cut = 0.0;
	for (int k = 0; k < 9; k++) {
		float a = h(vec2(float(k), 3.0)) * 3.14, o = h(vec2(float(k), 8.0)) - 0.4;
		vec2 d = vec2(cos(a), sin(a));
		vec2 q = p - vec2(o * 0.9, (h(vec2(float(k), 5.0)) - 0.5) * 0.5);
		float along = dot(q, d);
		cut = max(cut, smoothstep(0.0007, 0.0002, abs(dot(q, vec2(-d.y, d.x)))) * smoothstep(0.09, 0.05, abs(along)));
	}
	c *= 1.0 - 0.42 * cut * (1.0 - far * 0.6);
	c = mix(c, c * 0.7, smoothstep(0.62, 0.8, n(p * 21.0 + 4.0)) * 0.35);
	ALBEDO = c;
	ROUGHNESS = 0.66 + 0.2 * grain;
	SPECULAR = 0.35;
}
