shader_type spatial;
render_mode unshaded;
// The aquarium tape on the corner television: fish drift past behind scan lines.
uniform float power = 1.0;
void fragment() {
	vec2 u = UV;
	vec2 c = u - 0.5;
	if (length(max(abs(c) - 0.44, 0.0)) > 0.055) { discard; }
	vec3 k = mix(vec3(0.02, 0.16, 0.35), vec3(0.1, 0.65, 0.8), 1.0 - u.y);
	for (int i = 0; i < 4; i++) {
		float f = float(i);
		float dir = mod(f, 2.0) < 0.5 ? 1.0 : -1.0;
		vec2 p = vec2(fract(0.23 * f + TIME * (0.035 + 0.012 * f) * dir) * 1.3 - 0.15, 0.22 + 0.15 * f + 0.015 * sin(TIME + f));
		vec2 q = (u - p) / 0.075;
		q.x *= dir;
		float d = min(length(vec2(q.x, q.y * 2.0)) - 0.8, max(abs(q.y) - (-q.x - 0.5), max(-q.x - 1.3, q.x)));
		k = mix(k, mix(vec3(1.0, 0.5, 0.1), vec3(1.0, 0.85, 0.2), mod(f, 2.0)), step(d, 0.0));
	}
	k = mix(k, vec3(0.02, 0.25, 0.12), step(1.0 - u.y, 0.12 + 0.09 * abs(sin(u.x * 30.0 + 0.3 * sin(TIME)))));
	k *= 0.82 + 0.18 * sin(u.y * 260.0) * (1.0 - smoothstep(0.004, 0.012, fwidth(u.y)));
	ALBEDO = mix(vec3(0.02, 0.025, 0.03), k * (1.2 - 1.6 * dot(c, c)), power);
}
