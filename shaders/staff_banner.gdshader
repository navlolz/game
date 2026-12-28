shader_type canvas_item;
// Notebook banner: the store's three stripes swimming along behind a clownfish.
uniform vec2 size = vec2(1000.0, 84.0);
void fragment() {
	vec2 p = UV * size;
	vec3 c = vec3(0.13, 0.05, 0.24);
	float d = (p.y + sin(p.x * 0.012 + 1.0) * 14.0 - 16.0) / 15.0;
	if (p.x > size.x * 0.52) {
		if (d > 0.0 && d < 1.0) { c = vec3(1.0, 0.16, 0.55); }
		else if (d >= 1.0 && d < 2.0) { c = vec3(0.5, 0.2, 0.95); }
		else if (d >= 2.0 && d < 3.0) { c = vec3(0.05, 0.72, 0.74); }
	}
	vec2 q = (p - vec2(size.x - 130.0, size.y * 0.52)) / 42.0;
	float b = length(vec2(q.x, q.y * (1.7 + 0.5 * q.x))) - 0.85;
	float t = max(abs(q.y) - (-q.x - 0.6) * 1.1, max(-q.x - 1.35, q.x));
	float f = min(b, t);
	if (f < 0.07) { c = vec3(0.1, 0.05, 0.12); }
	if (f < 0.0) { c = mix(vec3(1.0, 0.5, 0.12), vec3(1.0, 0.96, 0.86), step(0.55, fract(q.x * 1.6 + 0.2))); }
	if (length(q - vec2(0.5, -0.1)) < 0.1) { c = vec3(0.08); }
	COLOR = vec4(c, 1.0);
}
