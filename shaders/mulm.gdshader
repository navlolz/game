shader_type spatial;
render_mode cull_back, depth_draw_never;
// Mulm on the gravel: fluffy brown muck that thins out towards its edges, not smooth lumps.
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
float h(vec2 p) { return fract(sin(round(dot(p, vec2(127.1, 311.7)) * 10.0) * 0.1) * 43758.5453); }
float n2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1.0, 0.0)), f.x), mix(h(i + vec2(0.0, 1.0)), h(i + vec2(1.0, 1.0)), f.x), f.y);
}
void fragment() {
	vec2 p = wp.xz + wp.y * 0.7;
	float n = n2(p * 130.0) * 0.5 + n2(p * 310.0) * 0.32 + n2(p * 800.0) * 0.18;
	float edge = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	ALBEDO = COLOR.rgb * (0.55 + 0.9 * n);
	ALPHA = clamp(COLOR.a * smoothstep(0.12, 0.62, edge * (0.55 + 0.9 * n)), 0.0, 1.0);
	ROUGHNESS = 1.0;
	SPECULAR = 0.05;
}
