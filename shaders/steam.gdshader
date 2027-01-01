shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
// Two thin curls of steam over a mug. The strip always turns to face you.
float h(vec2 p) { return fract(sin(round(dot(p, vec2(127.1, 311.7)) * 10.0) * 0.1) * 43758.5453); }
float n(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y);
}
void vertex() {
	vec3 s = normalize(vec3(INV_VIEW_MATRIX[0].x, 0.0, INV_VIEW_MATRIX[0].z));
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(s, 0.0), vec4(0.0, 1.0, 0.0, 0.0), vec4(cross(s, vec3(0, 1, 0)), 0.0), MODEL_MATRIX[3]);
}
void fragment() {
	float y = 1.0 - UV.y;
	float a = 0.0;
	for (int k = 0; k < 2; k++) {
		float f = float(k);
		float x = 0.4 + 0.2 * f + (n(vec2(y * 2.2 - TIME * 0.45, f * 9.0)) - 0.5) * 0.7 * y;
		float w = 0.045 + 0.1 * y;
		a += exp(-pow(abs(UV.x - x) / w, 2.0)) * n(vec2(y * 3.0 - TIME * 0.6, 4.0 + f * 5.0));
	}
	ALBEDO = vec3(1.0, 0.97, 0.92);
	ALPHA = clamp(a * smoothstep(0.0, 0.12, y) * smoothstep(1.0, 0.35, y) * 0.3, 0.0, 1.0);
}
