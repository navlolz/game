// The shop's warm downlights and neon, worked out in the material itself: it looks the same with any
// number of lamps, on every graphics setting and in the browser, and needs no real light sources.
uniform float lamps = 1.0;        // 0 = switched off
uniform float neon = 1.0;
uniform vec4 neon_a : source_color = vec4(0.26, 0.62, 1.0, 1.0);
uniform vec4 neon_b : source_color = vec4(0.12, 0.72, 0.76, 1.0);
uniform float shop_l = -8.0;
uniform float shop_r = 8.0;

vec3 shop_light(vec3 p, vec3 n) {
	float sum = 0.0;
	float k = clamp(floor((p.x - shop_l) / 4.0), 0.0, floor((shop_r - shop_l) / 4.0) - 1.0);
	for (int i = -1; i <= 1; i++) {
		float x = shop_l + (k + float(i) + 0.5) * 4.0;
		if (x < shop_l || x > shop_r) { continue; }
		for (int j = 0; j < 2; j++) {
			vec3 d = vec3(x, 3.3, j == 0 ? -3.4 : 2.3) - p;
			float l2 = dot(d, d);
			vec3 u = d / sqrt(l2);
			sum += max(dot(n, u) + 0.12, 0.0) * smoothstep(0.42, 0.95, u.y) * 9.0 / (l2 + 2.0);
		}
	}
	return vec3(1.0, 0.80, 0.56) * sum * lamps;
}
// light from the two neon tubes that run along the top of the walls (all four sides)
vec3 cove_light(vec3 p) {
	float w = min(min(p.x - shop_l, shop_r - p.x), min(p.z + 6.0, 6.0 - p.z));
	vec2 d = vec2(max(w, 0.0), 3.24 - p.y);
	float g = 1.0 / (1.0 + dot(d, d) * 9.0);
	return (neon_a.rgb * 0.8 + neon_b.rgb * 0.35) * g * neon;
}
