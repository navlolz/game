shader_type spatial;
render_mode cull_disabled, depth_draw_never;
// The surface in the little test aquarium: it sloshes when the tank is set down and ripples where water comes in.
uniform float slosh = 0.0;
uniform float stir = 0.0;
uniform vec2 stir_at = vec2(0.0);
varying vec2 q;
float wave(vec2 p, float t) {
	float d = length((p - stir_at) * vec2(0.145, 0.095));
	float w = sin(d * 260.0 - t * 17.0) * exp(-d * 11.0) * 0.6;
	w += sin(p.x * 11.0 + p.y * 7.0 + t * 6.0) * 0.16 + sin(p.x * 17.0 - p.y * 13.0 - t * 8.3) * 0.12;
	return w * stir * 0.0022 + sin(p.x * 1.57 + sin(t * 9.0)) * cos(t * 9.0) * slosh * 0.006;
}
void vertex() {
	q = VERTEX.xz / vec2(0.145, 0.095);
	VERTEX.y += wave(q, TIME);
}
void fragment() {
	float e = 0.02;
	float h = wave(q, TIME);
	vec2 g = vec2(wave(q + vec2(e, 0.0), TIME) - h, wave(q + vec2(0.0, e), TIME) - h) / (e * vec2(0.145, 0.095));
	vec3 n = normalize(vec3(-g.x * 1.5, 1.0, -g.y * 1.5));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz) * (FRONT_FACING ? 1.0 : -1.0);
	float f = pow(clamp(1.0 - abs(dot(NORMAL, VIEW)), 0.0, 1.0), 3.0);
	ALBEDO = vec3(0.45, 0.72, 0.8);
	ROUGHNESS = 0.04;
	SPECULAR = 0.9;
	EMISSION = vec3(0.75, 0.72, 0.65) * f * 0.3 + vec3(1.0) * smoothstep(0.18, 0.5, length(g)) * 0.18;
	ALPHA = 0.3 + 0.5 * f;
}
