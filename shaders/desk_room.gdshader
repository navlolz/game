shader_type canvas_item;
// Behind the shop computer: the back room in the evening, a lamp's glow on the wall and a wooden desk.
uniform vec2 size = vec2(1600.0, 900.0);
float h1(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5); }
float n2(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h1(i), h1(i + vec2(1, 0)), f.x), mix(h1(i + vec2(0, 1)), h1(i + vec2(1, 1)), f.x), f.y);
}
void fragment() {
	vec2 p = UV * size;
	float desk = size.y - 96.0;
	vec3 c = mix(vec3(0.15, 0.07, 0.1), vec3(0.08, 0.035, 0.07), UV.y);
	c *= 0.92 + 0.08 * step(3.0, mod(p.x, 62.0));                       // panelled wall
	if (p.y > desk) {
		float g = n2(vec2(p.x * 0.012, p.y * 0.35)) * 0.6 + n2(vec2(p.x * 0.05, p.y * 1.4)) * 0.4;
		c = mix(vec3(0.3, 0.145, 0.075), vec3(0.45, 0.235, 0.12), g);
		c *= 0.75 + 0.25 * smoothstep(desk, desk + 6.0, p.y);
	}
	// the lamp from the upper right, and the blue of the fish tanks next door from the left
	vec2 l = (p - vec2(size.x * 0.98, size.y * 0.12)) / size.y;
	c += vec3(0.55, 0.28, 0.09) * exp(-dot(l, l) * 3.2);
	vec2 k = (p - vec2(0.0, size.y * 0.45)) / size.y;
	c += vec3(0.02, 0.16, 0.19) * exp(-dot(k, k) * 6.0) * (0.9 + 0.1 * sin(TIME * 0.8));
	c += (h1(p + fract(TIME)) - 0.5) * 0.012;
	COLOR = vec4(c, 1.0);
}
