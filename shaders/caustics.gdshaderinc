// Animated underwater caustics: the bright, wobbly web of light a rippling surface throws onto the bottom.
// Two layers of warped cell edges, drifting in different directions, multiplied together.
vec2 _c_h2(vec2 p) {
	p = vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)));
	return fract(sin(p) * 43758.5453);
}
float _c_layer(vec2 p, float t) {
	vec2 ip = floor(p);
	vec2 fp = fract(p);
	float f1 = 8.0;
	float f2 = 8.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 g = vec2(float(x), float(y));
			vec2 o = 0.5 + 0.42 * sin(t + 6.2831 * _c_h2(ip + g));
			float d = length(g + o - fp);
			if (d < f1) { f2 = f1; f1 = d; } else if (d < f2) { f2 = d; }
		}
	}
	return 1.0 - smoothstep(0.0, 0.12, f2 - f1);   // bright thin lines along cell edges
}
float caustics(vec2 uv, float t) {
	vec2 w = uv + 0.08 * vec2(sin(uv.y * 3.1 + t * 0.7), cos(uv.x * 2.7 - t * 0.6));
	float a = _c_layer(w * 1.0 + vec2(t * 0.05, t * 0.03), t * 0.9);
	float b = _c_layer(w * 1.37 - vec2(t * 0.04, -t * 0.05) + 3.7, t * 1.1);
	return pow(clamp(a * 0.6 + b * 0.6, 0.0, 1.2), 2.0);
}
