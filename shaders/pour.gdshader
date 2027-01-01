shader_type spatial;
render_mode cull_disabled, depth_draw_never;
// A thin sheet of water running over a lip: fine threads that stretch as they fall.
uniform float speed = 1.5;
uniform float opacity = 0.6;
float h(vec2 p) { return fract(sin(round(dot(p, vec2(41.3, 289.1)) * 10.0) * 0.1) * 43758.5); }
float n(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y);
}
void fragment() {
	float fall = sqrt(UV.y + 0.03);          // falling water speeds up, so the pattern stretches
	vec2 q = vec2(UV.x * 34.0 + 0.6 * n(vec2(UV.x * 6.0, fall * 5.0 - TIME * speed)), fall * 7.0 - TIME * speed * 3.0);
	float a = n(q) * 0.6 + n(q * vec2(2.3, 1.7) + 9.0) * 0.4;
	float thread = smoothstep(0.35, 0.95, a);
	float edge = smoothstep(0.0, 0.05, UV.x) * smoothstep(1.0, 0.95, UV.x);
	ALBEDO = mix(vec3(0.45, 0.68, 0.78), vec3(0.95, 0.99, 1.0), thread);
	ROUGHNESS = 0.08;
	SPECULAR = 0.8;
	NORMAL = normalize(NORMAL + vec3((a - 0.5) * 0.9, 0.0, 0.0));
	ALPHA = clamp((0.28 + 0.6 * thread) * edge * opacity * 1.3, 0.0, 0.92);
}
