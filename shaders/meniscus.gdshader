shader_type spatial;
// Water bending around something that floats: a soft rim that catches the lamp on the far side and is dark on the near one.
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;
varying vec2 q;
void vertex() { q = VERTEX.xz; }
void fragment() {
	float r = length(q);
	float rim = smoothstep(0.5, 0.68, r) * smoothstep(1.0, 0.68, r);
	float side = -q.y / max(r, 0.001);
	ALBEDO = side > 0.0 ? vec3(0.93, 0.98, 1.0) : vec3(0.02, 0.05, 0.07);
	ALPHA = rim * (0.02 + 0.15 * abs(side));
}
