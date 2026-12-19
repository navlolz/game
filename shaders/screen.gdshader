shader_type spatial;
render_mode unshaded;
// A computer monitor showing the store's desktop: ocean wallpaper, app icons, an open window
// and a taskbar, with a faint pixel grid and glass reflection.
uniform float brightness = 1.0;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

void fragment() {
	vec2 uv = UV;
	// wallpaper: deep water gradient with light shafts and drifting waves
	vec3 col = mix(vec3(0.05, 0.45, 0.7), vec3(0.01, 0.1, 0.25), uv.y);
	float rays = pow(max(0.0, sin(uv.x * 9.0 + uv.y * 3.0 + TIME * 0.2)), 6.0) * (1.0 - uv.y) * 0.25;
	col += vec3(0.5, 0.8, 1.0) * rays;
	col += vec3(0.2, 0.5, 0.6) * smoothstep(0.012, 0.0, abs(uv.y - 0.2 - 0.02 * sin(uv.x * 14.0 + TIME))) * 0.4;
	// sandy bottom
	col = mix(col, vec3(0.75, 0.65, 0.45), smoothstep(0.86, 0.9, uv.y + 0.02 * sin(uv.x * 10.0)));
	// desktop icons down the left
	for (int i = 0; i < 5; i++) {
		vec2 c = vec2(0.05, 0.08 + float(i) * 0.14);
		vec2 d = abs(uv - c) / vec2(0.028, 0.045);
		if (max(d.x, d.y) < 1.0) {
			vec3 ic = 0.5 + 0.5 * cos(6.28 * (float(i) * 0.17 + vec3(0.0, 0.33, 0.67)));
			col = ic;
		}
	}
	// an open shop window
	vec2 w0 = vec2(0.2, 0.12), w1 = vec2(0.78, 0.8);
	if (uv.x > w0.x && uv.x < w1.x && uv.y > w0.y && uv.y < w1.y) {
		col = vec3(0.95, 0.96, 0.97);
		if (uv.y < w0.y + 0.06) col = vec3(0.12, 0.35, 0.6);   // title bar
		else {
			vec2 g = (uv - vec2(w0.x + 0.02, w0.y + 0.1)) / vec2(0.135, 0.2);
			vec2 f = fract(g);
			if (g.x >= 0.0 && g.x < 4.0 && g.y >= 0.0 && g.y < 3.0 && f.x < 0.88 && f.y < 0.9) {
				col = vec3(0.86, 0.9, 0.93);
				if (f.y < 0.55) col = 0.55 + 0.4 * cos(6.28 * (hash(floor(g)) + vec3(0.0, 0.3, 0.6)));
				if (f.y > 0.65 && f.y < 0.72 && f.x < 0.6) col = vec3(0.3);
				if (f.y > 0.76 && f.y < 0.83 && f.x < 0.3) col = vec3(0.15, 0.6, 0.3);
			}
		}
	}
	// taskbar
	if (uv.y > 0.94) {
		col = vec3(0.08, 0.1, 0.13);
		if (abs(uv.x - 0.5) < 0.012 && abs(uv.y - 0.97) < 0.018) col = vec3(0.3, 0.6, 1.0);
		if (uv.x > 0.9) col = mix(col, vec3(0.8), step(0.965, uv.y) * step(uv.y, 0.975) * step(0.91, uv.x) * step(uv.x, 0.97));
	}
	// pixel grid and glass sheen
	vec2 px = fract(uv * vec2(320.0, 180.0));
	col *= 0.92 + 0.08 * step(0.15, px.x) * step(0.15, px.y);
	col += vec3(0.06) * smoothstep(0.3, 0.0, abs(uv.x - uv.y * 0.6 - 0.15));
	ALBEDO = col * brightness;
}
